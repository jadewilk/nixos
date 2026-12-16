{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.localDef.services.nextcloud;
in
{
  options.localDef.services.nextcloud = {
    domain = lib.mkOption {
      type = lib.types.str;
    };
  };

  config = {
    services.nextcloud = {
      enable = true;
      package = pkgs.nextcloud35;
      enableImagemagick = true;
      imaginary.enable = true;
      settings.preview_format = "webp";
      https = true;
      maxUploadSize = "8G";
      database.createLocally = true;
      hostName = cfg.domain;
      config = {
        dbtype = "pgsql";
      };
      settings = {
        trusted_domains = [ ];
        trusted_proxies = [ "127.0.0.1" ];
        log_type = "systemd";
        default_phone_region = "GB";
      };
    };

    services.nginx.virtualHosts.${cfg.domain} = {
      forceSSL = true;
      enableACME = true;
      locations = {
        "~ \\.(?:css|js|mjs|svg|gif|png|jpg|jpeg|ico|wasm|tflite|map|html|ttf|bcmap|mp4|webm|ogg|flac)$".extraConfig =
          lib.mkForce ''
            try_files $uri /index.php$request_uri;
            access_log off;
            location ~ \.mjs$ {
              default_type text/javascript;
            }
            location ~ \.wasm$ {
              default_type application/wasm;
            }
          '';
        "~ \.woff2?$".extraConfig = ''
          try_files $uri /index.php$request_uri;
          expires 7d;
          access_log off;
        '';
      };
    };

    networking.domains.subDomains.${cfg.domain} = {
      a.data = config.networking.domains.subDomains.${config.networking.fqdn}.a.data;
      aaaa.data = config.networking.domains.subDomains.${config.networking.fqdn}.aaaa.data;
    };
  };
}
