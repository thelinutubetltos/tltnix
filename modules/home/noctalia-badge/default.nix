# The TLTnix badge on the desktop of Noctalia desktops (Hyprland, niri,
# Sway): a see-through sticker above the wallpaper, bottom right on every
# screen, so any wallpaper shows TLTnix without changing the picture.
# Placed from each screen's resolution and scale at login, and again when
# the Displays app changes them. `desktopBadge = false;` in the host's
# variables.nix turns it off.
{
  pkgs,
  lib,
  host,
  ...
}: let
  vars = import ../../../hosts/${host}/variables.nix;
  enable = vars.desktopBadge or true;
  py = pkgs.writers.writePython3Bin "tltnix-desktop-badge-py" {
    flakeIgnore = ["E501"];
  } (builtins.readFile ./tltnix-desktop-badge.py);
  tool = pkgs.writeShellScriptBin "tltnix-desktop-badge" ''
    export PATH=${lib.makeBinPath [pkgs.wlr-randr]}:$PATH
    export TLTNIX_BADGE_IMAGE=${../../../assets/branding/tltnix-badge.png}
    exec ${py}/bin/tltnix-desktop-badge-py ${lib.optionalString (!enable) "--off"} "$@"
  '';
in {
  home.packages = [tool];
  # Before Noctalia starts, so it reads the badge with the rest of its config.
  # "-": a failure here must never keep the bar from starting.
  systemd.user.services.noctalia.Service.ExecStartPre = ["-${tool}/bin/tltnix-desktop-badge"];
}
