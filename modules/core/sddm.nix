# SDDM is a display manager for X11 and Wayland
{
  pkgs,
  config,
  lib,
  host,
  username,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  desktop = vars.desktop or "hyprland";
  # Login session for the chosen desktop (plasma/cosmic sessions come from
  # their own NixOS modules).
  session = desktop;
  sddmWallpaper = "/var/lib/sddm-wallpaper/current.jpg";
  foreground = config.stylix.base16Scheme.base00;
  textColor = config.stylix.base16Scheme.base05;
  sddm-astronaut = pkgs.sddm-astronaut.override {
    embeddedTheme = "pixel_sakura";
    # FontSize scales the whole login form (fields, text, icons). Theme default is 11.
    themeConfig = (
      if lib.hasSuffix "sakura_static.png" config.stylix.image
      then {
        FormPosition = "left";
        Blur = "2.0";
        HourFormat = "h:mm AP";
      }
      else if lib.hasSuffix "studio.png" config.stylix.image
      then {
        Background = pkgs.fetchurl {
          url = "https://raw.githubusercontent.com/anotherhadi/nixy-wallpapers/refs/heads/main/wallpapers/studio.gif";
          sha256 = "sha256-qySDskjmFYt+ncslpbz0BfXiWm4hmFf5GPWF2NlTVB8=";
        };
        HourFormat = "h:mm AP";
        HeaderTextColor = "#${textColor}";
        DateTextColor = "#${textColor}";
        TimeTextColor = "#${textColor}";
        LoginFieldTextColor = "#${textColor}";
        PasswordFieldTextColor = "#${textColor}";
        UserIconColor = "#${textColor}";
        PasswordIconColor = "#${textColor}";
        WarningColor = "#${textColor}";
        LoginButtonBackgroundColor = "#${foreground}";
        SystemButtonsIconsColor = "#${foreground}";
        SessionButtonTextColor = "#${textColor}";
        VirtualKeyboardButtonTextColor = "#${textColor}";
        DropdownBackgroundColor = "#${foreground}";
        HighlightBackgroundColor = "#${textColor}";
      }
      else {
        FormPosition = "left";
        Blur = "4.0";
        # Kept in sync with the desktop (Noctalia) wallpaper by the user service
        # in modules/home/sddm-wallpaper-sync.nix. Seeded from stylixImage.
        Background = sddmWallpaper;
        HourFormat = "h:mm AP";
        HeaderTextColor = "#${textColor}";
        DateTextColor = "#${textColor}";
        TimeTextColor = "#${textColor}";
        LoginFieldTextColor = "#${textColor}";
        PasswordFieldTextColor = "#${textColor}";
        UserIconColor = "#${textColor}";
        PasswordIconColor = "#${textColor}";
        WarningColor = "#${textColor}";
        LoginButtonBackgroundColor = "#${config.stylix.base16Scheme.base01}";
        SystemButtonsIconsColor = "#${textColor}";
        SessionButtonTextColor = "#${textColor}";
        VirtualKeyboardButtonTextColor = "#${textColor}";
        DropdownBackgroundColor = "#${config.stylix.base16Scheme.base01}";
        HighlightBackgroundColor = "#${textColor}";
        FormBackgroundColor = "#${config.stylix.base16Scheme.base01}";
      }
    ) // {FontSize = "18";};
  };
in {
  services.displayManager = {
    defaultSession = session;
    # Hyprland: offer only the Hyprland session (hides stray extra sessions).
    sessionPackages = lib.mkIf (desktop == "hyprland") (lib.mkForce [
      (pkgs.runCommand "hyprland-session" {
        passthru.providedSessions = ["hyprland"];
      } ''
        mkdir -p $out/share/wayland-sessions
        cp ${pkgs.hyprland}/share/wayland-sessions/hyprland.desktop $out/share/wayland-sessions/
      '')
    ]);
    sddm = {
      package = lib.mkDefault pkgs.kdePackages.sddm; # Plasma sets its own
      extraPackages = [sddm-astronaut];
      enable = true;
      wayland.enable = true;
      theme = "sddm-astronaut-theme";
      settings = let
        vars = import ../../hosts/${host}/variables.nix;
        keyboardLayout = vars.keyboardLayout or "us";
        keyboardVariant = vars.keyboardVariant or "";
      in {
        General = {
          DefaultSession = "${session}.desktop";
        };
        X11 = {
          XkbLayout = keyboardLayout;
          XkbVariant = keyboardVariant;
        };
      };
    };
  };

  # Ensure Wayland SDDM also sees XKB defaults
  systemd.services.display-manager.environment = let
    vars = import ../../hosts/${host}/variables.nix;
    keyboardLayout = vars.keyboardLayout or "us";
    keyboardVariant = vars.keyboardVariant or "";
  in ({XKB_DEFAULT_LAYOUT = keyboardLayout;}
    // lib.optionalAttrs (keyboardVariant != "") {XKB_DEFAULT_VARIANT = keyboardVariant;});

  # Writable by the user so the desktop wallpaper can be mirrored here
  # (SDDM cannot read /home/<user>, which is mode 700).
  systemd.tmpfiles.rules = [
    "d /var/lib/sddm-wallpaper 0755 ${username} users -"
    "C ${sddmWallpaper} 0644 ${username} users - ${config.stylix.image}"
  ];

  environment.systemPackages = [sddm-astronaut];
}
