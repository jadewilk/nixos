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
      host = "0.0.0.0";
      # reference https://docs.immich.app/install/config-file/
      settings = {
        server.externalDomain = "https://${cfg.domain}";
        ffmpeg.accel = "qsv";
        passwordLogin.enabled = false;
        passkey.enabled = false;
        newVersionCheck.enabled = false;
        machineLearning.clip = {
          enabled = true;
          modelName = "ViT-SO400M-16-SigLIP2-384__webli";
        };
        job = {
          backgroundTask.concurrency = 5;
          faceDetection.concurrency = 100;
          library.concurrency = 5;
          metadataExtraction.concurrency = 100;
          migration.concurrency = 5;
          notifications.concurrency = 5;
          ocr.concurrency = 100;
          search.concurrency = 100;
          sidecar.concurrency = 5;
          smartSearch.concurrency = 100;
          thumbnailGeneration.concurrency = 50;
          videoConversion.concurrency = 5;
        };
        oauth = {
          enabled = true;
          clientId = "immich";
          clientSecret._secret = config.age.secrets.immichOauth2Secret.path;
          issuerUrl = "https://idm.fogbox.uk/oauth2/openid/immich";
          tokenEndpointAuthMethod = "client_secret_post";
          scope = "openid email profile";
          signingAlgorithm = "ES256";
          storageLabelClaim = "sub";
          roleClaim = "immich_role";
        };
        notifications.smtp = {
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
        proxyPass = "http://127.0.0.1:${toString config.services.immich.port}";
        proxyWebsockets = true;
        extraConfig = ''
          client_max_body_size 50000m;
          proxy_read_timeout 600s;
          proxy_send_timeout 600s;
          send_timeout 600s;
        '';
      };
    };

    networking.domains.subDomains.${cfg.domain} = {
      a.data = config.networking.domains.subDomains.${config.networking.fqdn}.a.data;
      aaaa.data = config.networking.domains.subDomains.${config.networking.fqdn}.aaaa.data;
    };
  };
}
