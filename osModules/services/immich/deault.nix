{
  config,
  lib,
  ...
}:
let
  cfg = config.localDef.services.immich;
in
{
  options.localDef.services.immich = {
    domain = lib.mkOption {
      type = lib.types.str;
    };
  };

  config = {
    services.immich = {
      enable = true;
      accelerationDevices = null;
      settings = {
        server.externalDomain = "https://${cfg.domain}";
        ffmpeg.accel = "enabled";
        # look at https://docs.immich.app/administration/oauth
        # https://docs.immich.app/administration/email-notification
      };
    };

    users.users.immich.extraGroups = [
      "video"
      "render"
    ];

    services.nginx.virtualHosts.${cfg.domain} = {
      enableACME = true;
      forceSSL = true;
      locations."/" = {
        proxyPass = "http://[::1]${toString config.services.immich.port}";
        proxyWebsockets = true;
        extraConfig = ''
          client_max_body_size 50000m;
          proxy_read_timeout 600s;
          proxy_send_timeout 600s;
          send_timeout 600s;
        '';
      };
    };
  };
}
