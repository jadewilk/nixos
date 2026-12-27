{
  pkgs,
  config,
  lib,
  ...
}:
let
  url = "https://fw-download.ubnt.com/data/unifi-os-server/e092-linux-x64-6.0.24-505c8a4f-4ea0-58f5-8d6b-51c934151388.24-x64";
  hash = "sha256-UhtbpMYnrYpn6EenvJNZJ9uYiSwvkxiKj4j4A98cvNQ=";
  imageFile =
    pkgs.runCommand "image.tar"
      {
        src = pkgs.fetchurl {
          inherit url hash;
        };
      }
      ''
        ${pkgs.unzip}/bin/unzip -p $src image.tar > $out || (($?==1))
      '';
  version = "6.0.24";
  arch = "linux-x64";
  image = "oci-archive:${imageFile}";

  stateDirectory = "/var/lib/uosserver";
  containerStateDirectories = [
    "/persistent"
    "/var/log"
    "/var/lib/uosserver"
    "/var/lib/unifi"
    "/var/lib/mongodb"
    "/etc/rabbitmq/ssl"
    "/data"
    "/srv"
  ];
  absoluteContainerStateDirectories = map (csd: "${stateDirectory}${csd}") containerStateDirectories;

  volumes = [
    "/sys/fs/cgroup:/sys/fs/cgroup:rw"
    "${entryPointScript}:/entrypoint.sh:ro"
    "${postgresServiceDropIn}:/lib/systemd/system/postgresql-cluster@14-upgrade.service.d/use-postgres-user.conf:ro"
    "${postgresServiceDropIn}:/lib/systemd/system/postgresql@14-main.service.d/use-postgres-user.conf:ro"
  ]
  ++ (lib.lists.zipListsWith (
    acsd: csd: "${acsd}:${csd}:U"
  ) absoluteContainerStateDirectories containerStateDirectories);

  unifiDomain = "unifi.${config.homelab.tld}";
  unifiNetwork = "uosnetwork";
  unifiNetworkShim = "uosnetwork-shim";
  unifiControllerIp = "192.168.1.3";
  unifiNetworkShimIp = "192.168.1.4";

  # borrowed from https://github.com/unihosted/unifi-os-server-docker/blob/c53d38166c410672f2217efe67b13f35a1d2af95/uos-entrypoint.sh
  # but modified for nix
  unifiSystemPropertiesPath = "/data/unifi/data/system.properties";
  setUnifiProperty = key: value: ''
    if [[ $(grep -c "^${key}=" "${unifiSystemPropertiesPath}") -ne 0 ]]
    then
        printf "UnifiProperties: Setting ${key} to ${value}\n"
        sed -i "s|^${key}=.*|${key}=${value}|" "${unifiSystemPropertiesPath}"
    else
        printf "UnifiProperties: appending ${key}=${value}\n"
        echo "${key}=${value}" >> "${unifiSystemPropertiesPath}"
    fi
  '';
  # see https://github.com/unihosted/unifi-os-server-docker/blob/91144ab74f2703b4713d22cc882303f37a71b72d/uos-entrypoint.sh#L216
  entryPointScript = pkgs.writeScript "entrypoint.sh" ''
    #!/bin/bash

    printf "\n\n=== RUNNING STARTUP ENTRYPOINT SCRIPT ===\n\n\n"

    # Ensure dpkg persistent directories exist
    source /etc/os-release
    if [ ! -f "/persistent/dpkg/$VERSION_CODENAME/actions" ]; then
      mkdir -p /persistent/dpkg/$VERSION_CODENAME/actions
    else
      printf "$VERSION_CODENAME actions directory already exists\n"
    fi
    if [ ! -f "/persistent/dpkg/$VERSION_CODENAME/packages" ]; then
      mkdir -p /persistent/dpkg/$VERSION_CODENAME/packages
    else
      printf "$VERSION_CODENAME packages directory already exists\n"
    fi

    # ensure that the controller ip is set - otherwise device adoption will fail and devices will adoption loop.
    # this doesnt not appear to get backed up? and uses loopback ip by default...
    # set on each start to ensure it is set + correct
    ${setUnifiProperty "system_ip" unifiControllerIp}

    DATA_DIR="/data"

     if [ ! -f "$DATA_DIR/uos_uuid" ]; then
        RAW_UUID=$(cat /proc/sys/kernel/random/uuid)
        # Force the version nibble to 5 so UOS treats the id as a v5 UUID.
        UOS_UUID=$(echo "$RAW_UUID" | sed 's/./5/15')
        echo "Generated UOS_UUID=$UOS_UUID"
        echo "$UOS_UUID" > $DATA_DIR/uos_uuid
    else
        printf "Using exising stored UUID $(cat $DATA_DIR/uos_uuid)\n"
        UOS_UUID=$(cat $DATA_DIR/uos_uuid)
    fi

    echo "${arch}" > /usr/lib/platform
    echo "UOSSERVER" > /usr/lib/app_model
    echo "UniFi OS Server" > /usr/lib/product_name
    echo "UOSSERVER.0000000.${version}.0000000.000000.0000" > /usr/lib/version

    ensure_dir() {
        local dir="$1" owner="$2"
        if [ ! -d "$dir" ]; then
            mkdir -p "$dir"
        fi
        
        chown -R "$owner" "$dir"
        chmod -R 755 "$dir"
    }


    ensure_dir "/var/log/nginx"     "nginx:nginx"
    ensure_dir "/var/log/mongodb"   "mongodb:mongodb"
    ensure_dir "/var/log/rabbitmq"  "rabbitmq:rabbitmq"
    ensure_dir "/var/log/postgresql"  "postgres:postgres"

    chown -R mongodb:mongodb /var/lib/mongodb

    PGDATA="/data/postgresql"
    if [ -d "$PGDATA" ]; then
        printf "Setting PostgreSQL permissions\n"
        chown -R postgres:postgres "$PGDATA"
        find "$PGDATA" -type d -exec chmod 755 {} \;
        find "$PGDATA" -type f -exec chmod 644 {} \;
        find "$PGDATA/14/main/data" -type d -exec chmod 700 {} \;
        find "$PGDATA/14/main/data" -type f -exec chmod 600 {} \;
        find "$PGDATA/14/apps/data" -type d -exec chmod 700 {} \;
        find "$PGDATA/14/apps/data" -type f -exec chmod 600 {} \;
    fi

    if [ ! -d /sys/devices/virtual/net/eth0 ] && [ -d /sys/devices/virtual/net/tap0 ]; then
        ip link add name eth0 link tap0 type macvlan
        ip link set eth0 up
    fi

    exec 3>&1
    (
        # Wait until systemd-journald has created its journal files.
        # journalctl exits 0 even without files, so check its output instead.
        while journalctl -n 0 2>&1 | grep -q "No journal files were found"; do
            sleep 1
        done
        exec journalctl -f --no-hostname -o short >&3 2>&3
    ) &

    printf "\n\n=== STARTUP ENTRYPOINT SCRIPT COMPLETE ===\n\n\n"

    exec /sbin/init
  '';

  # writeTextFile takes an attrset with a writer eg builtins.toJSON.this will need a toCONF
  postgresServiceDropIn = pkgs.writeTextFile {
    name = "postgresServiceDropIn";
    text = ''
      [Service]
      User=postgres
    '';
  };
in
{
  # annoying podman docker incompat https://github.com/podman-container-tools/podman/issues/4891#issuecomment-575778042
  # volume mount directories ARE NOT created if missing
  systemd.tmpfiles.settings.uosserver = lib.genAttrs absoluteContainerStateDirectories (csd: {
    d = {
      mode = "0755";
      user = "root";
      group = "root";
    };
  });

  # see https://www.unihosted.com/blog/running-unifi-os-server-in-docker
  # and https://github.com/leo60228/dotfiles/blob/395b43495bf499310589996b0b16ae93c082e401/systems/greenhouse/default.nix#L154-L210
  virtualisation.oci-containers.containers.uosserver = {
    inherit imageFile image volumes;
    entrypoint = "/entrypoint.sh";
    capabilities = {
      NET_RAW = true;
      NET_ADMIN = true;
    };
    networks = [
      unifiNetwork
    ];
    extraOptions = [
      "--add-host=host.docker.internal:host-gateway"
      "--add-host=host.containers.internal:host-gateway"
      "--systemd=always"
      "--cgroupns=host"
      "--tz=local"
      "--pids-limit=8192"
      "--ip=${unifiControllerIp}"
    ];
    tmpFs = {
      "/run" = [ "exec" ];
      "/run/lock" = [ ];
      "/tmp" = [ "exec" ];
      "/var/lib/journal" = [ ];
      "/var/opt/unifi/tmp" = [ "size=64m" ];
      "/data/unifi-core/config/http" = [ ];
    };
  };

  systemd.services.${config.virtualisation.oci-containers.containers.uosserver.serviceName}.serviceConfig =
    {
      Restart = lib.mkForce "always";
      StateDirectory = "uosserver";
    };

  homelab.dns.additionalLocalRecords = {
    "unifi" = unifiControllerIp;
  };

  networking.domains.subDomains.${unifiDomain} = {
    a.data = config.networking.domains.subDomains.${config.networking.fqdn}.a.data;
    aaaa.data = config.networking.domains.subDomains.${config.networking.fqdn}.aaaa.data;
  };

  services.nginx.virtualHosts.${unifiDomain} = {
    forceSSL = true;
    enableACME = true;
    locations."/" = {
      proxyPass = "https://${unifiControllerIp}:443";
      proxyWebsockets = true;
      recommendedProxySettings = false;
      # Headers from top level server config copied or they are lost https://gixy.io/plugins/proxy_set_header_redefinition/
      extraConfig = ''
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-Server $hostname;

        proxy_set_header Host $proxy_host;
        proxy_set_header Origin "";
        proxy_set_header Referer "";

        proxy_connect_timeout 60s;
        proxy_read_timeout 300s;
        proxy_send_timeout 300s;
      '';
    };
  };

  systemd.sockets.netavark-dhcp-proxy = {
    description = "Netavark DHCP proxy socket";
    socketConfig = {

      SocketGroup = "podman";
      ListenStream = "%t/podman/nv-proxy.sock";
      SocketMode = "0660";
    };

    wantedBy = [ "sockets.target" ];
  };

  systemd.services.netavark-dhcp-proxy = {
    description = "Netavark DHCP proxy service";

    serviceConfig = {
      Type = "exec";
      ExecStart = "${pkgs.netavark}/bin/netavark dhcp-proxy -a 30";
    };

    after = [ "netavark-dhcp-proxy.socket" ];
    requires = [ "netavark-dhcp-proxy.socket" ];
    startLimitIntervalSec = 0;

    wantedBy = [ "default.target" ];
  };

  systemd.network.netdevs = {
    "5-${unifiNetworkShim}" = {
      netdevConfig = {
        Kind = "macvlan";
        Name = unifiNetworkShim;
      };
      macvlanConfig = {
        Mode = "bridge";
      };
    };
  };
  systemd.network.networks = {
    "15-${config.homelab.routing.interfaces.lan}" = {
      macvlan = [
        unifiNetworkShim
      ];
    };
    "20-${unifiNetworkShim}" = {
      matchConfig.Name = unifiNetworkShim;
      matchConfig.Type = "ether";
      networkConfig = {
        Address = "${unifiNetworkShimIp}/${config.homelab.routing.systemd.networkd.subnet}";
      };
      routes = [
        {
          Destination = "${unifiControllerIp}/32";
        }
      ];
    };
  };
}
