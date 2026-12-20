{
  lib,
  host,
  ...
}: let
  desktop = (import ../../hosts/${host}/variables.nix).desktop or "hyprland";
in {
  # wayprompt is deliberately absent. Stylix replaced the target with
  # lib.mkRemovedOptionModule on 2026-11-22, which still declares
  # stylix.targets.wayprompt.enable and asserts whenever it is defined, so the
  # old `lib.optionalAttrs (options.stylix.targets ? wayprompt)` guard - which was
  # only needed while Stylix still shipped the real target - now breaks
  # evaluation. The stylix input is pinned past the removal, so nothing here
  # needs to disable it.
  stylix.targets = {
    # Avoid fetching GNOME Shell sources on non-GNOME systems (breaks on some remotes)
    gnome.enable = false;
    waybar.enable = false;
    rofi.enable = false;
    hyprland.enable = false;
    hyprlock.enable = false;
    ghostty.enable = false;
    yazi.enable = false;
    # Qt apps (TLTnix Update/Theme, KDE apps) follow the color scheme through
    # qtct on every desktop that has no Qt theming of its own. Plasma themes
    # Qt itself; COSMIC isn't covered here.
    qt = {
      enable = builtins.elem desktop ["hyprland" "niri" "sway" "xfce" "cinnamon"];
      platform = "qtct";
    };
  };
  # Plasma themes its own Qt/KDE apps; Stylix would fight it.
  stylix.targets.kde.enable = lib.mkIf (desktop == "plasma") false;
}
