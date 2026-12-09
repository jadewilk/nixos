{
  config,
  lib,
  ...
}:
let
  cfg = config.localDef.services.harmonia;
in
{
  options.localDef.services.harmonia = {
    domain = lib.mkOption {
      type = lib.types.str;
      default = "cache.${config.networking.fqdn}";
    };
    ageFile = lib.mkOption {
      type = lib.types.pathWith { inStore = true; };
    };
  };

  config = {
    age.secrets.harmonia.file = cfg.ageFile;

    services.harmonia.cache = {
      enable = true;
      signKeyPaths = [
        config.age.secrets.harmonia.path
      ];
    };

    services.nginx.virtualHosts.${cfg.domain} = {
      enableACME = true;
      forceSSL = true;
      locations."/".proxyPass = "http://127.0.0.1:5000";
    };

    networking.domains.subDomains.${cfg.domain} = {
      a.data = config.networking.domains.subDomains.${config.networking.fqdn}.a.data;
      aaaa.data = config.networking.domains.subDomains.${config.networking.fqdn}.aaaa.data;
    };
  };
}
