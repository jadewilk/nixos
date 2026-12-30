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
    age.secrets.immichOauth2Secret.file = ../../../secrets/immich/oauth2Secret.age;
    age.secrets.immichSmtpSecret.file = ../../../secrets/immich/smtpSecret.age;

    services.immich = {
      enable = true;
      accelerationDevices = null;
      # reference https://docs.immich.app/install/config-file/
      settings = {
        server.externalDomain = "https://${cfg.domain}";
        ffmpeg.accel = "enabled";
        passwordLogin.enabled = false;
        oauth = {
          clientId = "immich";
          clientSecret._secret = config.age.secrets.immichOauth2Secret.path;
          issuerUrl = "https://idm.fogbox.uk/oauth2/openid/immich";
          tokenEndpointAuthMethod = "client_secret_post";
          scope = "openid email profile";
          signingAlgorithm = "ES256";
          storageLabelClaim = "sub";
          roleClaim = "immich_role";
        };
        notifications = {
          enabled = true;
          from = "photos@services.fogbox.uk";
          replyTo = "photos@services.fogbox.uk";
          transport = {
            host = "fogbox.uk";
            port = 465;
            secure = true;
            username = "immich";
            password._secret = config.age.secrets.immichSmtpSecret.path;
          };
        };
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
