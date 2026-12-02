{
  ...
}:
{
  imports = [
    # original modules
    ./system/lanzaboote
    ./system/wireless
    ./system/deepSleep
    ./system/plymouth
    ./system/wayland
    ./system/networkManagerResolved
    ./system/sound
    ./system/bluetooth
    ./system/security
    ./system/powerProfiles
    ./system/timezoned

    ./environment/programs/homeManager

    # Desktop environments
    ./environment/desktops/gnome
    ./environment/desktops/sway
    ./environment/desktops/gamescope

    ./environment/containers
    ./environment/virtualisation
    ./environment/androidTools
    ./environment/dbTools
    ./environment/nixTools
    ./environment/mediaTools
    ./environment/mediaEditingTools
    ./environment/mediaAuthoringTools
    ./environment/flashingSerialTools
    ./environment/devTools
    ./environment/fileSyncTools
    ./environment/ime
    ./environment/printingScanning
    ./environment/fonts
    ./environment/desktopTools
    ./environment/messagingTools
    ./environment/writingReadingTools
    ./environment/fonts

    ./environment/programs/kanidm
    ./environment/programs/openssh
    ./environment/programs/gnomeKeyring
    ./environment/programs/flatpak

    # replaced modules
    # ./replaced/path/to/module.nix
    ./replaced/services/networking/wpa_supplicant.nix
  ];
}
