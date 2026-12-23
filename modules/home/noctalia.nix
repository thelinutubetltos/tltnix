{
  pkgs,
  lib,
  host,
  inputs,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  # The color scheme picked at install time (themes/default.nix), or null.
  scheme = (import ../../themes {inherit lib inputs;}) vars;
  # Noctalia keeps community palettes in its state dir, named after the
  # URL-encoded palette name.
  communityFile = lib.replaceStrings [" "] ["%20"] scheme.name + ".json";
  themeToml = lib.optionalString (scheme != null) (''
      [theme]
      mode = "${scheme.mode}"
      source = "${scheme.source}"
    ''
    + (
      if scheme.source == "builtin"
      then "builtin = \"${scheme.name}\"\n"
      else "community_palette = \"${scheme.name}\"\n"
    ));
  wallpaperName = baseNameOf (toString (vars.stylixImage or ""));
  # Using nixpkgs package by default
  noctaliaPkg = pkgs.noctalia;

  # To build the latest version from source via flake input:
  # 1. Re-enable the noctalia input in flake.nix
  # 2. Comment out the pkgs.noctalia line above
  # 3. Uncomment the two lines below:
  # system = pkgs.stdenv.hostPlatform.system;
  # noctaliaPkg = inputs.noctalia.packages.${system}.default;
  noctaliaServiceEntrypoint = pkgs.writeShellScript "noctalia-service-entrypoint" ''
    set -euo pipefail

    ${pkgs.psmisc}/bin/killall -q waybar 2>/dev/null || true
    ${pkgs.procps}/bin/pkill -x waybar 2>/dev/null || true
    ${pkgs.psmisc}/bin/killall -q swaync 2>/dev/null || true
    ${pkgs.procps}/bin/pkill -x swaync 2>/dev/null || true
    ${pkgs.procps}/bin/pkill -x noctalia 2>/dev/null || true
    ${pkgs.procps}/bin/pkill -f noctalia-shell 2>/dev/null || true
    ${pkgs.coreutils}/bin/sleep 0.4

    exec ${noctaliaPkg}/bin/noctalia
  '';
in {
  imports = [./noctalia-badge]; # TLTnix badge on the desktop, over any wallpaper
  home.packages = [noctaliaPkg];

  # tltnix: Noctalia's network widget already lists networks and toggles Wi-Fi,
  # so stop nm-applet's XDG autostart from adding a second Wi-Fi tray icon.
  xdg.configFile."autostart/nm-applet.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=NetworkManager Applet
    Hidden=true
  '';
  # Same for Bluetooth: Noctalia's bluetooth widget covers it, so blueman's
  # tray applet would be a second Bluetooth icon. (Blueman Manager itself
  # stays installed for the rare advanced setting.)
  xdg.configFile."autostart/blueman.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Blueman Applet
    Hidden=true
  '';
  systemd.user.services.noctalia = {
    Unit = {
      Description = "Noctalia panel service";
      # Started by the compositor (Hyprland, Niri or Sway); stops with it.
      PartOf = ["hyprland-session.target" "graphical-session.target"];
      After = ["hyprland-session.target" "graphical-session.target"];
    };
    Service = {
      Type = "simple";
      ExecStart = "${noctaliaServiceEntrypoint}";
      Restart = "on-failure";
      RestartSec = "1";
    };
  };

  # First login only: start Noctalia with the installer's color scheme,
  # Dark/Light mode and the TLTnix wallpapers. Never touches an existing
  # settings file, so changes made in Noctalia's settings are kept.
  home.activation.tltnixNoctaliaSettings = lib.hm.dag.entryAfter ["writeBoundary" "tltnixWallpapers"] (''
      state="''${XDG_STATE_HOME:-$HOME/.local/state}/noctalia"
      if [ ! -e "$state/settings.toml" ]; then
        run mkdir -p "$state/community-palettes"
        walls="$HOME/Pictures/Wallpapers"
        {
          echo 'config_version = 20'
          echo
          cat <<'EOF'
    ${themeToml}
    EOF
          # The TLTnix logo on the launcher button (icon from branding.nix).
          echo '[widget.launcher]'
          echo 'custom_image = "/run/current-system/sw/share/icons/hicolor/256x256/apps/tltnix.png"'
          echo
          echo '[wallpaper]'
          echo "directory = \"$walls\""
          if [ -n "${wallpaperName}" ] && [ -e "$walls/${wallpaperName}" ]; then
            echo
            echo '    [wallpaper.default]'
            echo "    path = \"$walls/${wallpaperName}\""
          fi
        } > "$state/settings.toml.new"
        run mv "$state/settings.toml.new" "$state/settings.toml"
        # Skip Noctalia's first-run welcome screen: its choices (wallpaper,
        # mode, palette) were already made in the installer.
        run touch "$state/.setup-complete"
    ''
    + lib.optionalString (scheme != null && scheme.source == "community") ''
      run install -m644 "${scheme.file}" "$state/community-palettes/${communityFile}"
    ''
    + ''
      fi
    '');

  # Ensure declarative v5 config directory exists
  home.activation.ensureNoctaliaConfigDir = lib.hm.dag.entryAfter ["writeBoundary"] ''
    set -eu
    DEST="$HOME/.config/noctalia"

    if [ ! -d "$DEST" ]; then
      $DRY_RUN_CMD mkdir -p "$DEST"
    fi
  '';
}
