{
  tltnix,
  config,
  pkgs,
  lib,
  ...
}:
let
  inherit (tltnix) extraMonitorSettings;
  keyboardLayout = tltnix.keyboardLayout;
  keyboardVariant = tltnix.keyboardVariant;
  toLua = lib.generators.toLua { };

  # Treat only known US-based variants as implying layout = "us".
  usVariants = [
    "dvorak"
    "colemak"
    "workman"
    "intl"
    "us-intl"
    "altgr-intl"
  ];
  normalizeUSVariant = v: if v == "us-intl" then "intl" else v;

  # If layout itself is a US variant (e.g., "dvorak", "us-intl"), normalize it
  layoutFromLayout = if builtins.elem keyboardLayout usVariants then "us" else keyboardLayout;
  variantFromLayout =
    if builtins.elem keyboardLayout usVariants then normalizeUSVariant keyboardLayout else "";

  # If the provided variant is a US variant, force layout to us; otherwise keep layout
  layoutFromVariant = if builtins.elem keyboardVariant usVariants then "us" else layoutFromLayout;
  variantFinal =
    if builtins.elem keyboardVariant usVariants then
      normalizeUSVariant keyboardVariant
    else if variantFromLayout != "" then
      variantFromLayout
    else
      keyboardVariant;

  hyprKbLayout = layoutFromVariant;
  hyprKbVariant = variantFinal;

  bindSettings =
    (import ./binds.nix { inherit tltnix; }).wayland.windowManager.hyprland.settings or { };
  binddEntries = bindSettings.bindd or [ ];
  bindmEntries = bindSettings.bindm or [ ];

  envEntries = ((import ./env.nix { }).wayland.windowManager.hyprland.settings.env or [ ]);
  execOnceEntries = (
    (import ./exec-once.nix { inherit tltnix; }).wayland.windowManager.hyprland.settings.exec-once
      or [ ]
  );
  animationSettings = (
    (import tltnix.animChoice { }).wayland.windowManager.hyprland.settings.animations or { }
  );
  windowRulesHyprlang = (
    (import ./windowrules.nix { }).wayland.windowManager.hyprland.extraConfig or ""
  );

  monitorLines = [
    "monitor=,preferred,auto,auto"
    "monitor=Virtual-1,1920x1080@60,auto,1"
  ]
  ++ builtins.filter (line: line != "") (
    map lib.strings.trim (lib.splitString "\n" extraMonitorSettings)
  );

  tltnixLuaConfig = {
    modifier = "SUPER";
    keyboard = {
      layout = hyprKbLayout;
      variant = hyprKbVariant;
    };
    theme = {
      base01 = config.lib.stylix.colors.base01;
      base08 = config.lib.stylix.colors.base08;
      base0C = config.lib.stylix.colors.base0C;
    };
    env = envEntries;
    execOnce = execOnceEntries;
    bindd = binddEntries;
    bindm = bindmEntries;
    monitorLines = monitorLines;
    animation = {
      enabled = animationSettings.enabled or true;
      bezier = animationSettings.bezier or [ ];
      animation = animationSettings.animation or [ ];
    };
    windowRulesHyprlang = windowRulesHyprlang;
  };
in
{
  home.packages = with pkgs; [
    awww
    grim
    slurp
    wl-clipboard
    swappy
    ydotool
    hyprpolkitagent
    (import ./displays {inherit pkgs;}) # Displays app: resolution, size, rotation (saves ~/.config/hypr/monitors.lua)
    hyprshot
    hyprshutdown
    hyprpicker
    #hyprland-qtutils # needed for banners and ANR messages
  ];
  systemd.user.targets.hyprland-session.Unit.Wants = [
    "xdg-desktop-autostart.target"
  ];
  # Place Files Inside Home Directory
  home.file = {
    # Link every wallpaper in the repo into ~/Pictures/Wallpapers (opt-in via
    # `linkRepoWallpapers = true;`). New installs instead get a normal,
    # writable folder with the TLTnix wallpapers (wallpapers-seed.nix).
    "Pictures/Wallpapers" = lib.mkIf (tltnix.linkRepoWallpapers or false) {
      source = ../../../wallpapers;
      recursive = true;
    };
    ".face.icon".source = ./face.jpg;
    ".config/face.jpg".source = ./face.jpg;
  };
  wayland.windowManager.hyprland = {
    configType = "lua";
    enable = true;
    package = pkgs.hyprland;
    systemd = {
      enable = true;
      enableXdgAutostart = true;
      variables = [ "--all" ];
    };
    xwayland = {
      enable = true;
    };
    extraConfig = ''
      require("tltnix.vars")
      require("tltnix.settings")
      require("tltnix.monitors")
      require("tltnix.env")
      require("tltnix.animations")
      require("tltnix.window_rules")
      require("tltnix.startup")
      require("tltnix.keybinds")
    '';
    extraLuaFiles = {
      "tltnix.vars" = {
        autoLoad = false;
        content = ''
          TLTNIX = ${toLua tltnixLuaConfig}
        '';
      };
      "tltnix.settings" = {
        autoLoad = false;
        content = ./lua/settings.lua;
      };
      "tltnix.monitors" = {
        autoLoad = false;
        content = ./lua/monitors.lua;
      };
      "tltnix.env" = {
        autoLoad = false;
        content = ./lua/env.lua;
      };
      "tltnix.animations" = {
        autoLoad = false;
        content = ./lua/animations.lua;
      };
      "tltnix.window_rules" = {
        autoLoad = false;
        content = ./lua/window_rules.lua;
      };
      "tltnix.startup" = {
        autoLoad = false;
        content = ./lua/startup.lua;
      };
      "tltnix.keybinds" = {
        autoLoad = false;
        content = ./lua/keybinds.lua;
      };
    };
  };
}
