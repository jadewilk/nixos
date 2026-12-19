{ config, ... }:
{
  imports = [ ./hardware-configuration.nix ];

  networking.hostId = "d60c7b2e";
  system.stateVersion = "24.11"; # Did you read the comment?

  homelab = {
    hostname = "rdg.uk.region.fogbox.uk";
    routing.interfaces.lan = "wlp2s0";
    services.nginx.enable = true;
    services.homeAssistant.enable = true;
  };

  age.secrets.wifiPasswords.file = ../../secrets/wifiPasswords.age;
  networking.wireless.enable = true;
  networking.wireless.secretsFile = config.age.secrets.wifiPasswords.path;
  networking.wireless.networks."Xiaomi AX3000T".pskRaw = "ext:clubhouse";

  homelab.services.kanidm = {
    enable = true;
    domain = "idm.fogbox.uk";
    backupCount = 0;
  };
}
