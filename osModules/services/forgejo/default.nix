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
    age.secrets.forgejoMailer = {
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
      secrets.mailer.PASSWD = config.age.secrets.forgejoMailer.path;
      settings = {
        server = {
          PROTOCOL = "fcgi+unix";
          DOMAIN = cfg.domain;
          ROOT_URL = "https://${cfg.domain}/";
          SSH_PORT = 22;
        };
        service = {
          DISABLE_REGISTRATION = false;
          ALLOW_ONLY_EXTERNAL_REGISTRATION = true;
          ENABLE_INTERNAL_SIGNIN = false;
          ENABLE_BASIC_AUTHENTICATION = false;
        };
        oauth2_client = {
          OPENID_CONNECT_SCOPES = "email profile ssh_publickeys";
          UPDATE_AVATAR = true;
          REGISTER_EMAIL_CONFIRM = true;
          ENABLE_AUTO_REGISTRATION = true;
          USERNAME = "preferred_username";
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
