# TLTnix Displays: simple screen settings for Hyprland (resolution, refresh
# rate, size, rotation, placement). Saves ~/.config/hypr/monitors.lua, which
# ../lua/monitors.lua loads after the TLTnix defaults.
{pkgs}: let
  python = pkgs.python3.withPackages (ps: [ps.pyside6]);
in
  pkgs.stdenvNoCC.mkDerivation {
    pname = "tltnix-displays";
    version = "1.0";
    dontUnpack = true;
    nativeBuildInputs = [pkgs.makeWrapper];
    installPhase = ''
      install -Dm755 ${./tltnix-displays.py} $out/libexec/tltnix-displays.py
      makeWrapper ${python}/bin/python3 $out/bin/tltnix-displays \
        --add-flags $out/libexec/tltnix-displays.py
      install -Dm644 /dev/stdin $out/share/applications/tltnix-displays.desktop <<'DESKTOP'
      [Desktop Entry]
      Type=Application
      Name=Displays
      Comment=Screen resolution, size and rotation
      Exec=tltnix-displays
      Icon=preferences-desktop-display
      Categories=System;Settings;
      Keywords=display;screen;monitor;resolution;scale;size;rotation;
      DESKTOP
    '';
  }
