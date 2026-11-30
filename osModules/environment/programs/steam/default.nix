{
  pkgs,
  ...
}:
{
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
    localNetworkGameTransfers.openFirewall = true;
    extraPackages = with pkgs; [
      mesa-demos
      gamescope
      mangohud
    ];
  };
  environment.systemPackages = with pkgs; [
    # for proton-ge
    asdf-vm
  ];
}
