{
  config,
  pkgs,
  lib,
  ...
}:
let
  domain = "cache.${config.homelab.tld}";
in
{
  options.homelab.nix.harmonia.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    example = true;
    description = ''
      Whether to enable the harmonia nix cache.
    '';
  };

  config = lib.mkIf config.homelab.nix.harmonia.enable {
    age.secrets.harmonia.file = ../../../secrets/harmonia.age;

    services.harmonia.cache = {
      enable = true;
      signKeyPaths = [
        config.age.secrets.harmonia.path
      ];
    };

    services.nginx.virtualHosts.${domain} = {
      enableACME = true;
      forceSSL = true;

      locations."/".extraConfig = ''
        proxy_pass http://127.0.0.1:5000;
        proxy_set_header Host $host;
        proxy_redirect http:// https://;
        proxy_http_version 1.1;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $connection_upgrade;
      '';
    };

    networking.domains.subDomains.${domain} = {
      a.data = config.networking.domains.subDomains.${config.networking.fqdn}.a.data;
      aaaa.data = config.networking.domains.subDomains.${config.networking.fqdn}.aaaa.data;
    };
  };
}
