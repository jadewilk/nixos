{
  inputs,
  pkgs,
  lib,
  config,
  ...
}:
{
  nixpkgs.config = {
    allowUnfree = true;
    permittedInsecurePackages = [
      "ventoy-1.1.18"
      "electron-41.10.7"
    ];
  };
  nix = {
    package = pkgs.nixVersions.nix_2_36;
    registry = lib.mapAttrs (_: value: { flake = value; }) {
      inherit (inputs) nixpkgs;
    };
    nixPath = lib.mapAttrsToList (key: value: "${key}=${value.to.path}") config.nix.registry;
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
        "auto-allocate-uids"
        "ca-derivations"
      ];
      auto-optimise-store = true;
      trusted-users = [ "philip" ];
      substituters = [
        "https://cache.rdg.uk.region.fogbox.uk"
        "https://cache.sou.uk.region.fogbox.uk"
      ];
      trusted-public-keys = [
        "cache.rdg.uk.region.fogbox.uk:1W1a9niT7Q2Y87ccGLWMEApflCrM52LTSnayA+uQCd0="
        "cache.sou.uk.region.fogbox.uk:SoPVblkJzi/SVTcsoAMUGoKUqTCsUT9arxv18iKncC0="
      ];
      http3 = true;
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "-d --delete-older-than 14d";
      persistent = true;
    };
  };
}
