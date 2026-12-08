{
  config,
  lib,
  ...
}:
let
  cfg = config.localDef.services.forgejo;
  svcCfg = config.services.forgejo.settings;
in
{
  options.localDef.services.forgejo = {
    domain = lib.mkOption {
      type = lib.types.str;
      default = "vcs.${config.homelab.tld}";
    };
  };

  config = {
    age.secrets.forgejo-mailer = {
      file = ../../../secrets/forgejo/mailer.age;
      mode = "400";
      owner = "forgejo";
    };

    services.openssh.extraConfig = ''
      Match User git
        AcceptEnv GIT_PROTOCOL
    '';

    services.forgejo = {
      enable = true;
      lfs.enable = true;
      database.type = "postgres";
      dump.enable = true;
      secrets.mailer.PASSWD = config.age.secrets.forgejo-mailer.path;
      settings = {
        server = {
          PROTOCOL = "fcgi+unix";
          DOMAIN = cfg.domain;
          ROOT_URL = "https://${cfg.domain}/";
          SSH_PORT = 22;
        };
        service = {
          DISABLE_REGISTRATION = true;
        };
        actions = {
          ENABLED = true;
          DEFAULT_ACTIONS_URL = "github";
        };
        mailer = {
          ENABLED = true;
          SMTP_ADDR = config.homelab.tld;
          FROM = "versioncontrol@services.${config.homelab.tld}";
        };
      };
    };

    networking.domains.subDomains.${cfg.domain} = {
      a.data = config.networking.domains.subDomains.${config.networking.fqdn}.a.data;
      aaaa.data = config.networking.domains.subDomains.${config.networking.fqdn}.aaaa.data;
    };

    services.nginx.virtualHosts.${cfg.domain} = {
      forceSSL = true;
      enableACME = true;
      extraConfig = ''
        client_max_body_size 512M;
        merge_slashes off;
      '';
      locations."/".extraConfig = ''
        fastcgi_pass unix:${svcCfg.server.HTTP_ADDR};
      '';
    };
  };
}
