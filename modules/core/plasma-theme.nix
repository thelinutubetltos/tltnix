# TLTnix look for KDE Plasma, in two versions with the Mauve accent:
#   dark  = Catppuccin Macchiato (the same palette as Noctalia on Hyprland)
#   light = Catppuccin Latte
# Both are installed and linked as Plasma's light/dark pair, so either can be
# picked in System Settings (Global Theme) and Plasma's automatic day/night
# switching flips between them. `tltnix.plasmaTheme` picks the default.
#
# Imported for `desktop = "plasma"` (modules/core/desktop.nix, which sets the
# default from `theme` in variables.nix) and by the installer ISO.
#
# When the host picked another color scheme (`tltnix.plasmaScheme`, from
# `colorScheme` in variables.nix), Plasma instead gets Breeze with that
# scheme's colors (Noctalia's KDE template) and matching Konsole colors.
# Everything is a system-wide default in /etc/xdg; users can change any of it.
{
  config,
  pkgs,
  lib,
  ...
}: let
  variant = config.tltnix.plasmaTheme;
  scheme = config.tltnix.plasmaScheme;
  custom = scheme != null && scheme.id != "catppuccin-macchiato-mauve";

  catppuccin-kde = pkgs.catppuccin-kde.override {
    flavour = ["macchiato" "latte"];
    accents = ["mauve"];
    winDecStyles = ["modern"];
  };
  iconsFor = flavor:
    pkgs.catppuccin-papirus-folders.override {
      inherit flavor;
      accent = "mauve";
    };

  palettes = {
    # Catppuccin Macchiato / Latte as "r,g,b"
    dark = {
      base = "36,39,58";
      text = "202,211,245";
      subtext0 = "165,173,203";
      subtext1 = "184,192,224";
      surface1 = "73,77,100";
      surface2 = "91,96,120";
      red = "237,135,150";
      green = "166,218,149";
      yellow = "238,212,159";
      blue = "138,173,244";
      mauve = "198,160,246";
      pink = "245,189,230";
      teal = "139,213,202";
    };
    light = {
      base = "239,241,245";
      text = "76,79,105";
      subtext0 = "108,111,133";
      subtext1 = "92,95,119";
      surface1 = "188,192,204";
      surface2 = "172,176,190";
      red = "210,15,57";
      green = "64,160,43";
      yellow = "223,142,29";
      blue = "30,102,245";
      mauve = "136,57,239";
      pink = "234,118,203";
      teal = "23,146,153";
    };
  };

  themes = {
    dark = {
      name = "TLTnix Dark";
      lookAndFeel = "Catppuccin-Macchiato-Mauve";
      colorScheme = "CatppuccinMacchiatoMauve";
      decoration = "__aurorae__svg__CatppuccinMacchiato-Modern";
      splash = "Catppuccin-Macchiato-Mauve-splash";
      icons = "Papirus-Dark";
      iconPkg = iconsFor "macchiato";
      # Bibata, not Catppuccin cursors: those render with Inkscape, which has
      # no binary cache build in this nixpkgs, so every install compiled it.
      cursor = "Bibata-Modern-Ice";
      konsole = "TLTnix-Dark";
      wallpaper = ../../wallpapers/tltnix/tltnix-ridges.jpg;
    };
    light = {
      name = "TLTnix Light";
      lookAndFeel = "Catppuccin-Latte-Mauve";
      colorScheme = "CatppuccinLatteMauve";
      decoration = "__aurorae__svg__CatppuccinLatte-Modern";
      splash = "Catppuccin-Latte-Mauve-splash";
      icons = "Papirus-Light";
      iconPkg = iconsFor "latte";
      cursor = "Bibata-Modern-Classic";
      konsole = "TLTnix-Light";
      wallpaper = ../../wallpapers/tltnix/misty-western-alps.jpg;
    };
  };
  t =
    if custom
    then
      themes.${variant}
      // {
        name = "TLTnix ${scheme.name}";
        lookAndFeel = "org.tltnix.desktop";
        colorScheme = "TLTnix";
        splash = "org.kde.breeze.desktop";
        iconPkg = pkgs.papirus-icon-theme;
        konsole = "TLTnix";
      }
    else themes.${variant};
  # The host's wallpaper choice (stylixImage) wins over the theme's default,
  # like on every other desktop.
  wallpaper =
    if config.tltnix.plasmaWallpaper != null
    then config.tltnix.plasmaWallpaper
    else t.wallpaper;

  # The chosen scheme as a KDE color scheme. Its color groups also go into
  # /etc/xdg/kdeglobals, which is where Plasma reads the active colors.
  roleNames = builtins.filter (n: n != "terminal") (builtins.attrNames scheme.roles);
  kdeColors =
    builtins.replaceStrings
    (map (r: "{{colors.${r}.default.rgb_csv}}") roleNames ++ ["ColorScheme=noctalia" "Name=noctalia"])
    (map (r: scheme.rgb scheme.roles.${r}) roleNames ++ ["ColorScheme=TLTnix" "Name=${t.name}"])
    (builtins.readFile ../../themes/kde-colors.template);
  kdeColorsPkg = pkgs.writeTextDir "share/color-schemes/TLTnix.colors" kdeColors;

  # A "TLTnix" global theme: Breeze (Dark) whose defaults are the scheme's
  # colors, Papirus icons and the Bibata cursor. Plasma applies the global
  # theme's defaults on first login (over /etc/xdg), so the colors must be
  # named here, not only in kdeglobals.
  breezeLnf = "${pkgs.kdePackages.plasma-workspace}/share/plasma/look-and-feel/${
    if variant == "dark"
    then "org.kde.breezedark.desktop"
    else "org.kde.breeze.desktop"
  }";
  lnfPkg = pkgs.runCommand "tltnix-look-and-feel" {} ''
    d=$out/share/plasma/look-and-feel/org.tltnix.desktop
    mkdir -p $d/contents
    cp -r ${breezeLnf}/contents/layouts ${breezeLnf}/contents/previews $d/contents/
    cat > $d/metadata.json <<'EOF'
    ${builtins.toJSON {
      KPackageStructure = "Plasma/LookAndFeel";
      KPlugin = {
        Id = "org.tltnix.desktop";
        Name = t.name;
        Description = "TLTnix: Breeze with the ${scheme.name} colors";
        Authors = [{Name = "TLTnix";}];
        License = "GPL-2.0-or-later";
        Version = "1.0";
      };
      X-Plasma-APIVersion = "2";
    }}
    EOF
    cat > $d/contents/defaults <<'EOF'
    [kdeglobals][KDE]
    widgetStyle=Breeze

    [kdeglobals][General]
    ColorScheme=TLTnix

    [kdeglobals][Icons]
    Theme=${t.icons}

    [plasmarc][Theme]
    name=default

    [kcminputrc][Mouse]
    cursorTheme=${t.cursor}

    [kwinrc][org.kde.kdecoration2]
    library=org.kde.breeze
    theme=Breeze

    [ksplashrc][KSplash]
    Theme=org.kde.breeze.desktop
    EOF
  '';

  # Konsole colors for the chosen scheme, in the "r,g,b" form used below.
  schemeKonsolePalette = let
    c = scheme.colors;
    n = c.terminal.normal;
    b = c.terminal.bright;
    rgb = scheme.rgb;
  in {
    base = rgb (c.terminal.background or c.surface);
    text = rgb (c.terminal.foreground or c.on_surface);
    subtext0 = rgb c.on_surface_variant;
    ansi = map (k: [(rgb n.${k}) (rgb b.${k})]) ["black" "red" "green" "yellow" "blue" "magenta" "cyan" "white"];
  };

  # Konsole color schemes and profiles for both versions.
  konsoleScheme = v: p: ''
    [General]
    Description=${p.description or "${themes.${v}.name} (Catppuccin)"}
    Opacity=1

    ${lib.concatMapStrings (slot: ''
      [${slot}]
      Color=${p.base}
    '') ["Background" "BackgroundIntense" "BackgroundFaint"]}
    [Foreground]
    Color=${p.text}
    [ForegroundIntense]
    Color=${p.text}
    [ForegroundFaint]
    Color=${p.subtext0}
    ${lib.concatImapStrings (i: c: let
      n = toString (i - 1);
    in ''
      [Color${n}]
      Color=${builtins.elemAt c 0}
      [Color${n}Intense]
      Color=${builtins.elemAt c 1}
      [Color${n}Faint]
      Color=${builtins.elemAt c 0}
    '') (p.ansi or [
      [p.surface1 p.surface2]
      [p.red p.red]
      [p.green p.green]
      [p.yellow p.yellow]
      [p.blue p.blue]
      [p.mauve p.pink]
      [p.teal p.teal]
      [p.subtext1 p.subtext0]
    ])}
  '';
  konsoleProfile' = name: colors: ''
    [Appearance]
    ColorScheme=${colors}
    Font=JetBrainsMono Nerd Font,12,-1,5,400,0,0,0,0,0,0,0,0,0,0,1

    [General]
    Name=${name}
    Parent=FALLBACK/
  '';
  konsoleProfile = v: konsoleProfile' themes.${v}.name themes.${v}.konsole;
  konsole = pkgs.runCommand "tltnix-konsole-themes" {} (lib.concatMapStrings (v: ''
    mkdir -p $out/share/konsole
    cat > $out/share/konsole/${themes.${v}.konsole}.colorscheme <<'EOF'
    ${konsoleScheme v palettes.${v}}
    EOF
    cat > $out/share/konsole/${themes.${v}.konsole}.profile <<'EOF'
    ${konsoleProfile v}
    EOF
  '') ["dark" "light"]
  + lib.optionalString custom ''
    cat > $out/share/konsole/TLTnix.colorscheme <<'EOF'
    ${konsoleScheme variant (schemeKonsolePalette // {description = t.name;})}
    EOF
    cat > $out/share/konsole/TLTnix.profile <<'EOF'
    ${konsoleProfile' t.name "TLTnix"}
    EOF
  '');

  # Plasma keeps wallpapers per user, so set it once on each user's first
  # Plasma login.
  setWallpaper = pkgs.writeShellScript "tltnix-plasma-wallpaper" ''
    marker="''${XDG_STATE_HOME:-$HOME/.local/state}/tltnix/plasma-wallpaper-set"
    [ -e "$marker" ] && exit 0
    sleep 3
    ${pkgs.kdePackages.plasma-workspace}/bin/plasma-apply-wallpaperimage ${wallpaper} && {
      # The TLTnix logo on the start-menu button (icon "tltnix", branding.nix).
      ${pkgs.kdePackages.qttools}/bin/qdbus org.kde.plasmashell /PlasmaShell \
        org.kde.PlasmaShell.evaluateScript '${launcherIconJs}'
      mkdir -p "$(dirname "$marker")"
      touch "$marker"
    }
  '';
  launcherIconJs = lib.concatStrings [
    "panels().forEach(function (p) { p.widgets().forEach(function (w) {"
    "  if (/kickoff|kicker/.test(w.type)) { w.currentConfigGroup = [\"General\"]; w.writeConfig(\"icon\", \"tltnix\"); w.reloadConfig(); }"
    "}); });"
  ];
in {
  options.tltnix.plasmaTheme = lib.mkOption {
    type = lib.types.enum ["dark" "light"];
    default = "dark";
    description = "Default TLTnix Plasma theme (both are installed).";
  };
  options.tltnix.plasmaWallpaper = lib.mkOption {
    type = lib.types.nullOr lib.types.path;
    default = null;
    description = "The host's wallpaper (stylixImage), or null for the theme's default.";
  };
  options.tltnix.plasmaScheme = lib.mkOption {
    type = lib.types.nullOr lib.types.attrs;
    default = null;
    description = "The host's color scheme (themes/default.nix), or null for TLTnix's Catppuccin.";
  };

  config = {
    environment.systemPackages = [
      catppuccin-kde
      t.iconPkg # has Papirus, Papirus-Dark and Papirus-Light
      pkgs.bibata-cursors
      konsole
    ]
    ++ lib.optionals custom [kdeColorsPkg lnfPkg];

    environment.etc = {
      "xdg/kdeglobals".text = lib.optionalString custom (kdeColors + "\n") + lib.generators.toINI {} {
        General.ColorScheme = t.colorScheme;
        Icons.Theme = t.icons;
        KDE = {
          LookAndFeelPackage = t.lookAndFeel;
          # The light/dark pair for System Settings and automatic switching.
          # With a picked scheme, its global theme is used for its own mode
          # and plain Breeze for the other.
          DefaultLightLookAndFeel =
            if custom
            then
              (
                if variant == "light"
                then t.lookAndFeel
                else "org.kde.breeze.desktop"
              )
            else themes.light.lookAndFeel;
          DefaultDarkLookAndFeel =
            if custom
            then
              (
                if variant == "dark"
                then t.lookAndFeel
                else "org.kde.breezedark.desktop"
              )
            else themes.dark.lookAndFeel;
        };
      };
      "xdg/kwinrc".text = lib.generators.toINI {} {
        "org.kde.kdecoration2" =
          {
            ButtonsOnLeft = "";
            ButtonsOnRight = "IAX";
          }
          // (
            if custom
            then {
              library = "org.kde.breeze";
              theme = "Breeze";
            }
            else {
              library = "org.kde.kwin.aurorae";
              theme = t.decoration;
            }
          );
      };
      "xdg/kcminputrc".text = lib.generators.toINI {} {
        Mouse.cursorTheme = t.cursor;
      };
      "xdg/ksplashrc".text = lib.generators.toINI {} {
        KSplash.Theme = t.splash;
      };
      # Nested KDE group; written by hand because toINI escapes the brackets.
      "xdg/kscreenlockerrc".text = ''
        [Greeter][Wallpaper][org.kde.image][General]
        Image=file://${wallpaper}
        PreviewImage=file://${wallpaper}
      '';
      "xdg/konsolerc".text = lib.generators.toINI {} {
        "Desktop Entry".DefaultProfile = "${t.konsole}.profile";
      };
      "xdg/autostart/tltnix-plasma-wallpaper.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=TLTnix wallpaper
        Exec=${setWallpaper}
        OnlyShowIn=KDE;
        NoDisplay=true
        X-KDE-autostart-phase=2
      '';
    };
  };
}
