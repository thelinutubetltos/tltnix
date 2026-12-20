# The desktop picked at install time: `desktop = "<name>";` in the host's
# variables.nix:
#   hyprland, niri, sway  tiling Wayland desktops with the Noctalia shell
#   plasma                KDE Plasma 6
#   cosmic                COSMIC
#   xfce, cinnamon        classic desktops (X11)
# Noctalia and the tiling-desktop pieces are left out for the others.
{
  host,
  lib,
  pkgs,
  inputs,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  scheme = (import ../../themes {inherit lib inputs;}) vars;
  desktop = vars.desktop or "hyprland";
  theme = vars.theme or "dark"; # TLTnix Dark or Light (Plasma)
in {
  # KDE Plasma gets the TLTnix look (Catppuccin Macchiato/Latte, Mauve).
  imports = lib.optional (desktop == "plasma") ./plasma-theme.nix;

  assertions = [
    {
      assertion = builtins.elem desktop ["hyprland" "niri" "sway" "plasma" "cosmic" "xfce" "cinnamon"];
      message = "variables.nix: desktop must be hyprland, niri, sway, plasma, cosmic, xfce or cinnamon (it is \"${desktop}\").";
    }
  ];

  services.desktopManager.plasma6.enable = desktop == "plasma";
  services.desktopManager.cosmic.enable = desktop == "cosmic";
  # COSMIC's own first-run wizard repeats what the TLTnix installer asked.
  environment.cosmic.excludePackages = lib.optional (desktop == "cosmic") pkgs.cosmic-initial-setup;

  programs.niri.enable = desktop == "niri";
  programs.sway = lib.mkIf (desktop == "sway") {
    enable = true;
    wrapperFeatures.gtk = true;
  };
  environment.systemPackages =
    # App store (Flathub, set up in flatpak.nix): Plasma brings Discover and
    # COSMIC its Store; the other desktops get GNOME Software.
    lib.optionals (builtins.elem desktop ["hyprland" "niri" "sway" "xfce" "cinnamon"]) [pkgs.gnome-software]
    ++ lib.optionals (desktop == "plasma") [pkgs.kdePackages.discover]
    ++ lib.optionals (desktop == "niri") [pkgs.xwayland-satellite] # X11 apps on Niri
    ++ lib.optionals (builtins.elem desktop ["niri" "sway"]) [
      pkgs.hyprpolkitagent # password prompts
      pkgs.grim # screenshots
      pkgs.slurp
      pkgs.wl-clipboard
    ];

  services.xserver = lib.mkIf (builtins.elem desktop ["xfce" "cinnamon"]) {
    enable = true;
    desktopManager.xfce.enable = desktop == "xfce";
    desktopManager.cinnamon.enable = desktop == "cinnamon";
  };
}
// lib.optionalAttrs (desktop == "plasma") {
  tltnix.plasmaTheme = theme;
  tltnix.plasmaScheme = scheme;
  tltnix.plasmaWallpaper = vars.stylixImage or null;
}
