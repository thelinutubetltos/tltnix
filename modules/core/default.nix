{
  inputs,
  host,
  ...
}: let
  # Import the host-specific variables.nix
  vars = import ../../hosts/${host}/variables.nix;
in {
  imports = [
    ./boot.nix
    ./boot-menu.nix
    ./remote-help.nix
    ./fingerprint.nix
    ./browser.nix
    ./desktop.nix
    ./wallpapers.nix
    ./flatpak.nix
    ./fonts.nix
    ./hardware.nix
    ./local-ai
    ./network.nix
    ./nfs.nix
    ./nh.nix
    ./quickshell.nix
    ./packages.nix
    ./printing.nix
    # Conditionally import the display manager module
    (
      if vars.displayManager == "tui"
      then ./ly.nix
      else ./sddm.nix
    )
    ./security.nix
    ./services.nix
    ./steam.nix
    ./stylix.nix
    ./syncthing.nix
    ./system.nix
    ./file-manager.nix
    ./theme-switcher
    ./rebuild.nix
    ./branding.nix
    ./updates
    ./user.nix
    ./virtualisation.nix
    ./xserver.nix
    ./cachix.nix
    inputs.stylix.nixosModules.stylix
  ];
}
