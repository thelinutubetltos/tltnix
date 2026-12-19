# Shared by the Niri and Sway desktops (niri.nix, sway.nix): the commands
# their keybinds start, matching the Hyprland desktop's.
{
  vars,
  config,
}: let
  terminal = vars.terminal or "kitty";
  browser = vars.browser or "firefox";
  noctalia = args: ["noctalia" "msg"] ++ args;
in {
  terminal =
    {
      kitty = "kitty";
      ghostty = "ghostty";
      alacritty = "alacritty";
      wezterm = "wezterm";
      konsole = "konsole";
    }.${
      terminal
    } or terminal;
  browser =
    {
      google-chrome = "google-chrome-stable";
      zen = "zen-beta";
    }.${
      browser
    } or browser;
  fileManager = (import ../../file-manager.nix vars).command;
  keyboardLayout = vars.keyboardLayout or "us";
  keyboardVariant = vars.keyboardVariant or "";
  colors = config.lib.stylix.colors.withHashtag;

  # name -> command (as a list of words) for the shared shell bindings.
  inherit noctalia;
  launcher = noctalia ["panel-toggle" "launcher"];
  clipboard = noctalia ["panel-toggle" "clipboard"];
  controlCenter = noctalia ["panel-toggle" "control-center"];
  notifications = noctalia ["panel-toggle" "control-center" "notifications"];
  settings = noctalia ["settings-toggle"];
  wallpaper = noctalia ["panel-toggle" "wallpaper"];
  lock = noctalia ["session" "lock"];
  screenshotRegion = noctalia ["screenshot-region"];
  screenshotScreen = noctalia ["screenshot-fullscreen"];
  screenshotWindow = noctalia ["screenshot-window"];
  volumeUp = noctalia ["volume-up"];
  volumeDown = noctalia ["volume-down"];
  volumeMute = noctalia ["volume-mute"];
  micMute = noctalia ["mic-mute"];
  brightnessUp = noctalia ["brightness-up"];
  brightnessDown = noctalia ["brightness-down"];
  mediaPlay = noctalia ["media" "toggle"];
  mediaNext = noctalia ["media" "next"];
  mediaPrev = noctalia ["media" "previous"];
}
