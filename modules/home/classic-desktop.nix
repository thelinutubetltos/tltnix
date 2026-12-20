# Xfce and Cinnamon: use the Stylix GTK theme (the color scheme) and icons,
# and give new users the TLTnix wallpaper on their first login.
{
  config,
  lib,
  pkgs,
  host,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  desktop = vars.desktop or "hyprland";
  gtkTheme = config.gtk.theme.name or "adw-gtk3";
  iconTheme = config.gtk.iconTheme.name or "Papirus-Dark";
  wallpaper = vars.stylixImage;
  terminal = (import ./tiling/common.nix {inherit vars config;}).terminal;
  xfconfQuery = "${pkgs.xfce.xfconf}/bin/xfconf-query";
  # The scheme's panel color as 0..1 channels for xfconf.
  panelColor = let
    hex = config.lib.stylix.colors.base01;
    chan = i: toString ((lib.fromHexString (builtins.substring i 2 hex)) / 255.0);
  in
    map chan [0 2 4];

  setWallpaper = pkgs.writeShellScript "tltnix-wallpaper" ''
    marker="''${XDG_STATE_HOME:-$HOME/.local/state}/tltnix/wallpaper-set"
    [ -e "$marker" ] && exit 0
    ${
      if desktop == "xfce"
      then ''
        # Wait for the desktop (it creates the backdrop settings), then set
        # the image for every monitor and workspace, creating the settings
        # where they don't exist yet.
        for i in $(seq 1 30); do pgrep -u "$USER" -x xfdesktop >/dev/null && break; sleep 1; done
        sleep 2
        monitors=$(${pkgs.xorg.xrandr}/bin/xrandr --listactivemonitors | awk 'NR>1 {print $NF}')
        [ -n "$monitors" ] || exit 1
        for m in $monitors; do
          for w in 0 1 2 3; do
            ${xfconfQuery} -c xfce4-desktop -p "/backdrop/screen0/monitor$m/workspace$w/last-image" -n -t string -s ${wallpaper}
            ${xfconfQuery} -c xfce4-desktop -p "/backdrop/screen0/monitor$m/workspace$w/image-style" -n -t int -s 5
          done
        done
        for p in $(${xfconfQuery} -c xfce4-desktop -l | grep '/last-image$'); do
          ${xfconfQuery} -c xfce4-desktop -p "$p" -s ${wallpaper}
        done
        # The panel writes its defaults on first start, so this has to come
        # after it: follow the GTK theme's colors instead of its own dark style.
        ${xfconfQuery} -c xfce4-panel -p /panels/dark-mode -n -t bool -s false
        for panel in $(${xfconfQuery} -c xfce4-panel -l | grep -oE '^/panels/panel-[0-9]+' | sort -u); do
          ${xfconfQuery} -c xfce4-panel -p "$panel/background-style" -n -t uint -s 1
          ${xfconfQuery} -c xfce4-panel -p "$panel/background-rgba" -n \
            -t double -t double -t double -t double \
            ${lib.concatMapStringsSep " " (v: "-s ${v}") panelColor} -s 1
        done
        # The TLTnix logo on the Applications menu button.
        for p in $(${xfconfQuery} -c xfce4-panel -l | grep -E '^/plugins/plugin-[0-9]+$'); do
          if [ "$(${xfconfQuery} -c xfce4-panel -p "$p")" = applicationsmenu ]; then
            ${xfconfQuery} -c xfce4-panel -p "$p/button-icon" -n -t string -s tltnix
          fi
        done
      ''
      else ''
        sleep 4
        ${pkgs.glib}/bin/gsettings set org.cinnamon.desktop.background picture-uri 'file://${wallpaper}' || exit 1
        # The TLTnix logo on the menu button: Cinnamon writes the menu applet's
        # settings file on first start, then picks up changes to it.
        for i in $(seq 1 30); do ls ~/.config/cinnamon/spices/menu@cinnamon.org/*.json >/dev/null 2>&1 && break; sleep 1; done
        for f in ~/.config/cinnamon/spices/menu@cinnamon.org/*.json; do
          [ -e "$f" ] && ${pkgs.python3}/bin/python3 - "$f" <<'PY'
        import json, sys
        p = sys.argv[1]; d = json.load(open(p))
        if "menu-custom" in d: d["menu-custom"]["value"] = True
        if "menu-icon" in d: d["menu-icon"]["value"] = "tltnix"
        json.dump(d, open(p, "w"), indent=4)
        PY
        done
        # The applet only reads its settings when it starts: reload it so the
        # logo shows now, not only after the next login.
        ${pkgs.glib}/bin/gdbus call --session --dest org.Cinnamon --object-path /org/Cinnamon \
          --method org.Cinnamon.ReloadXlet 'menu@cinnamon.org' 'APPLET' >/dev/null 2>&1 || true
      ''
    }
    mkdir -p "$(dirname "$marker")" && touch "$marker"
  '';
in {
  xdg.configFile."autostart/tltnix-wallpaper.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=TLTnix wallpaper
    Exec=${setWallpaper}
    NoDisplay=true
  '';

  # Xfce's own theme settings override GTK's settings.ini.
  xfconf.settings = lib.mkIf (desktop == "xfce") {
    xsettings = {
      "Net/ThemeName" = gtkTheme;
      "Net/IconThemeName" = iconTheme;
    };
    xfwm4."general/theme" = "Default";
  };

  # Xfce's "open a terminal" (Ctrl+Alt+T, menus) uses the chosen terminal.
  xdg.configFile."xfce4/helpers.rc" = lib.mkIf (desktop == "xfce") {
    text = "TerminalEmulator=${terminal}\n";
  };

  # Cinnamon keeps its theme names in dconf.
  dconf.settings = lib.mkIf (desktop == "cinnamon") {
    "org/cinnamon/desktop/interface" = {
      gtk-theme = gtkTheme;
      icon-theme = iconTheme;
    };
    "org/cinnamon/desktop/wm/preferences".theme = gtkTheme;
    # Cinnamon's "open a terminal" (Ctrl+Alt+T, menus) uses the chosen one.
    "org/cinnamon/desktop/default-applications/terminal".exec = terminal;
  };
}
