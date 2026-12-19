{
  username,
  ...
}:
# Idle lock screen (hypridle -> hyprlock), styled to match SDDM and the
# Noctalia bar: same wallpaper as SDDM (kept in sync with the Noctalia
# wallpaper by sddm-wallpaper-sync), big clock, big password field,
# green (#60a054) accent with gold (#FFD700) highlights. Sizes are large on
# purpose for readability.
let
  wallpaper = "/var/lib/sddm-wallpaper/current.jpg";
  font = "Inter Display";
  green = "rgb(60a054)";
  gold = "rgb(FFD700)";
  white = "rgba(255, 255, 255, 0.95)";
  shadow = {
    shadow_passes = 2;
    shadow_size = 4;
    shadow_color = "rgba(0, 0, 0, 0.6)";
  };
in
{
  programs.hyprlock = {
    enable = true;
    settings = {
      general = {
        hide_cursor = true;
        grace = 5;
        ignore_empty_input = true;
      };

      animations = {
        enabled = true;
        bezier = [ "ease, 0.25, 0.1, 0.25, 1" ];
        animation = [
          "fadeIn, 1, 4, ease"
          "fadeOut, 1, 4, ease"
          "inputFieldDots, 1, 2, ease"
        ];
      };

      background = [
        {
          monitor = "";
          path = wallpaper;
          color = "rgb(101418)"; # fallback if the wallpaper file is missing
          blur_passes = 2;
          blur_size = 6;
          brightness = 0.65;
          contrast = 1.0;
          vibrancy = 0.2;
        }
      ];

      label = [
        # Clock, e.g. 9:42
        ({
          monitor = "";
          text = ''cmd[update:1000] date +"%-I:%M"'';
          color = white;
          font_size = 140;
          font_family = "${font} Bold";
          position = "0, 260";
          halign = "center";
          valign = "center";
        } // shadow)
        # AM / PM
        ({
          monitor = "";
          text = ''cmd[update:1000] date +"%p"'';
          color = gold;
          font_size = 32;
          font_family = "${font} SemiBold";
          position = "0, 140";
          halign = "center";
          valign = "center";
        } // shadow)
        # Date, e.g. Monday, December 14
        ({
          monitor = "";
          text = ''cmd[update:60000] date +"%A, %B %-d"'';
          color = white;
          font_size = 30;
          font_family = "${font} Medium";
          position = "0, 85";
          halign = "center";
          valign = "center";
        } // shadow)
        # Greeting under the avatar
        ({
          monitor = "";
          text = "Welcome back, ${username}";
          color = white;
          font_size = 24;
          font_family = "${font} Medium";
          position = "0, -150";
          halign = "center";
          valign = "center";
        } // shadow)
        # Hint at the bottom
        ({
          monitor = "";
          text = "Type your password and press Enter";
          color = "rgba(255, 255, 255, 0.6)";
          font_size = 16;
          font_family = font;
          position = "0, 40";
          halign = "center";
          valign = "bottom";
        } // shadow)
      ];

      image = [
        {
          monitor = "";
          path = "/home/${username}/.config/face.jpg";
          size = 130;
          rounding = -1; # circle
          border_size = 4;
          border_color = green;
          position = "0, -60";
          halign = "center";
          valign = "center";
        }
      ];

      input-field = [
        ({
          monitor = "";
          size = "460, 72";
          position = "0, -250";
          halign = "center";
          valign = "center";
          rounding = 36;
          outline_thickness = 3;
          outer_color = green;
          inner_color = "rgba(0, 0, 0, 0.45)";
          font_color = white;
          font_family = font;
          check_color = gold;
          fail_color = "rgb(E5484D)";
          capslock_color = gold;
          fade_on_empty = false;
          dots_center = true;
          dots_size = 0.28;
          dots_spacing = 0.3;
          placeholder_text = "<span foreground=\"##FFFFFFAA\">Password</span>";
          fail_text = "<b>Wrong password ($ATTEMPTS)</b>";
          fail_timeout = 2500;
        } // shadow)
      ];
    };
  };
}
