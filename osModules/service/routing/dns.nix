{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.homelab.routing;

  dnsDomains = builtins.attrNames config.networking.domains.subDomains;
  simpleDataDomains = map (lib.removePrefix "*.") dnsDomains;

  getV4 = lib.mapAttrsToList (host: ip: "\"${host}. 86400 IN A ${ip}\"");
  hostsToLocalV4Pairs =
    hosts: builtins.listToAttrs (map (host: lib.nameValuePair host cfg.ip4) hosts);
  getLocalV4 = hosts: getV4 (hostsToLocalV4Pairs hosts);

  localData4 = getLocalV4 simpleDataDomains;
  localData6 = map (host: "\"${host}. 86400 IN AAAA ${cfg.linkLocal}\"") simpleDataDomains;
  trivialLocal4 = getLocalV4 config.homelab.dns.trivialLocalRecords;
  additionalLocal4 = getV4 config.homelab.dns.additionalLocalRecords;

  localData = localData4 ++ trivialLocal4 ++ additionalLocal4 ++ localData6;

  wildcardRecords = builtins.filter (lib.hasPrefix "*.") dnsDomains;
  localZoneDomains = map (lib.removePrefix "*.") wildcardRecords;
  localZone = map (host: "\"${host}\" redirect") localZoneDomains;

  adguardhomePort = 5353;
in
{
  options.homelab.dns = {
    trivialLocalRecords = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    additionalLocalRecords = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
    };
  };

  config = lib.mkIf config.homelab.routing.router.enable {
    networking.firewall.interfaces.${cfg.interfaces.lan} = {
      allowedTCPPorts = [
        53
        9153
        adguardhomePort
      ];
      allowedUDPPorts = [
        53
      ];
    };

    # Since we manage links using networkd, need to force disable resolved so 127.0.0.53 is free
    services.resolved.enable = lib.mkForce false;

    services.redis.servers.unbound = {
      enable = true;
      port = 6399;
    };

    services.unbound = {
      enable = true;
      package = pkgs.unbound.override {
        withRedis = true;
        withSystemd = true;
      };
      settings = {
        server = {
          verbosity = 1;
          extended-statistics = true;
          interface = [
            "0.0.0.0"
            "::0"
          ];
          port = 5300;
          access-control = [
            "127.0.0.1 allow"
            "::1 allow"
            "${config.homelab.routing.systemd.networkd.ipRange} allow"
            "fe80::/64 allow"
            "fd00::/8 allow"
            "2000::/3 allow"
          ];
          prefetch = true;
          prefetch-key = true;
          edns-buffer-size = 1232;
          module-config = "\"validator cachedb iterator\"";
          do-not-query-localhost = false;
          hide-identity = true;
          hide-version = true;
          prefer-ip6 = true;
          num-threads = 4;
          so-reuseport = true;
          rrset-cache-size = "512m";
          msg-cache-size = "256m";
          key-cache-size = "256m";
          neg-cache-size = "256m";

          so-rcvbuf = "4m";
          so-sndbuf = "4m";
          outgoing-range = 8192;
          num-queries-per-thread = 4096;

          serve-expired = true;
          serve-expired-ttl = 86400; # seconds
          serve-expired-ttl-reset = false;
          serve-expired-client-timeout = 0;

          cache-min-ttl = 3600;
          cache-max-ttl = 86400;

          private-address = [
            "10.0.0.0/8"
            "172.16.0.0/12"
            "192.168.0.0/16"
            "169.254.0.0/16"
            "fd00::/8"
            "fe80::/10"
          ];
          local-zone = localZone;
          local-data = localData;
        };
        remote-control = {
          control-enable = true;
          control-interface = "/run/unbound/unbound.socket";
        };
        cachedb = {
          backend = "\"redis\"";
          redis-server-host = "127.0.0.1";
          redis-server-port = config.services.redis.servers.unbound.port;
          redis-expire-records = true;
        };
      };
    };
    services.adguardhome = {
      enable = true;
      mutableSettings = false;
      settings = {
        http.address = "${cfg.ip4}:${builtins.toString adguardhomePort}";

        dns =
          let
            port = builtins.toString config.services.unbound.settings.server.port;
            local = [
              "[::1]:${port}"
              "127.0.0.1:${port}"
            ];

          in
          {
            bootstrap_dns = local;
            bootstrap_prefer_ipv6 = true;
            upstream_dns = local;
            upstream_mode = "parallel";
            enable_dnssec = false;
            serve_http3 = true;
            hostsfile_enabled = false;
            bind_hosts = [
              "127.0.0.1"
              "::1"
              cfg.ip4
            ];
            cache_enabled = false;
          };

        statistics.enabled = true;

        filtering = {
          protection_enabled = true;
          filtering_enabled = true;

          safe_search = {
            enabled = false;
          };
        };

        filters = (
          map
            (url: {
              enabled = true;
              url = url;
            })
            [
              "https://adguardteam.github.io/HostlistsRegistry/assets/filter_2.txt" # Ads
              "https://adguardteam.github.io/HostlistsRegistry/assets/filter_9.txt" # The Big List of Hacked Malware Web Sites
              "https://adguardteam.github.io/HostlistsRegistry/assets/filter_11.txt" # malicious url blocklist
            ]
        );
      };
    };
  };
}
