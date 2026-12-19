# The TLTnix Sway desktop: Sway (i3-style tiling Wayland compositor) with the
# Noctalia shell instead of swaybar, keybinds matching the Hyprland desktop.
# Window colors follow the color scheme through Stylix.
{
  config,
  lib,
  host,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  c = import ./tiling/common.nix {inherit vars config;};
  mod = "Mod4";
  run = words: "exec ${lib.escapeShellArgs words}";
  ws = lib.range 1 9;
in {
  wayland.windowManager.sway = {
    enable = true;
    package = null; # the system's Sway (programs.sway in modules/core/desktop.nix)
    checkConfig = false;
    wrapperFeatures.gtk = true;
    config = {
      modifier = mod;
      terminal = c.terminal;
      menu = lib.escapeShellArgs c.launcher;
      bars = []; # Noctalia is the bar
      # Sway names its first workspace after the first workspace keybind in
      # the config (Super+0, i.e. 10), so start on 1 explicitly.
      defaultWorkspace = "workspace number 1";
      gaps.inner = 8;
      window.titlebar = false;
      floating.titlebar = false;
      input."type:keyboard" =
        {xkb_layout = c.keyboardLayout;}
        // lib.optionalAttrs (c.keyboardVariant != "") {xkb_variant = c.keyboardVariant;};
      input."type:touchpad" = {
        tap = "enabled";
        natural_scroll = "enabled";
      };
      startup = [
        {command = "systemctl --user start noctalia.service";}
        {command = "systemctl --user start hyprpolkitagent.service";}
        {command = "wl-paste --type text --watch cliphist store";}
        {command = "wl-paste --type image --watch cliphist store";}
      ];
      keybindings = lib.mkOptionDefault ({
          "${mod}+Return" = "exec ${c.terminal}";
          "${mod}+Shift+Return" = run c.launcher;
          "${mod}+w" = "exec ${c.browser}";
          "${mod}+t" = "exec ${c.fileManager}";
          "${mod}+Mod1+t" = "exec tltnix-theme";
          "${mod}+v" = run c.clipboard;
          "${mod}+Mod1+n" = run c.notifications;
          "${mod}+Shift+comma" = run c.settings;
          "${mod}+Mod1+w" = run c.wallpaper;
          "${mod}+Ctrl+l" = run c.lock;
          "${mod}+Shift+s" = run c.screenshotRegion;
          "${mod}+Ctrl+s" = run c.screenshotScreen;
          "${mod}+Mod1+s" = run c.screenshotWindow;
          "Print" = run c.screenshotRegion;
          "${mod}+q" = "kill";
          "${mod}+f" = "fullscreen toggle";
          "${mod}+Shift+f" = "floating toggle";
          "${mod}+h" = "focus left";
          "${mod}+j" = "focus down";
          "${mod}+k" = "focus up";
          "${mod}+l" = "focus right";
          "${mod}+Shift+h" = "move left";
          "${mod}+Shift+j" = "move down";
          "${mod}+Shift+k" = "move up";
          "${mod}+Shift+l" = "move right";
          "${mod}+Shift+c" = "exit";
          "${mod}+Shift+q" = null; # Super+Q closes windows instead
          "${mod}+d" = null; # the launcher is Super+Shift+Enter
          "XF86AudioRaiseVolume" = run c.volumeUp;
          "XF86AudioLowerVolume" = run c.volumeDown;
          "XF86AudioMute" = run c.volumeMute;
          "XF86AudioMicMute" = run c.micMute;
          "XF86MonBrightnessUp" = run c.brightnessUp;
          "XF86MonBrightnessDown" = run c.brightnessDown;
          "XF86AudioPlay" = run c.mediaPlay;
          "XF86AudioNext" = run c.mediaNext;
          "XF86AudioPrev" = run c.mediaPrev;
        }
        // builtins.listToAttrs (lib.concatMap (n: [
            {
              name = "${mod}+${toString n}";
              value = "workspace number ${toString n}";
            }
            {
              name = "${mod}+Shift+${toString n}";
              value = "move container to workspace number ${toString n}";
            }
          ])
          ws));
    };
  };
}
