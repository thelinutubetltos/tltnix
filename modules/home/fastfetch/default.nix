# Lines are kept short (about 40 characters) so they still fit when a tiling
# desktop squeezes the terminal to half width: kitty and other terminals
# re-wrap text already on screen when a window narrows, which scrambles
# long lines.
# Shells start it through `tltnix-fastfetch`, which picks how to draw the logo
# for the terminal it runs in: kitty's image protocol where it's fully
# supported, sixel in Konsole, and coloured text (chafa) anywhere else. (Forcing
# kitty's protocol in Konsole left "Gi=0;ENOTSUPPORTED:" in the prompt.)
{pkgs, ...}: let
  logoFile = ../../../assets/branding/tltnix-logo-512.png;
in {
  home.packages = [
    (pkgs.writeShellScriptBin "tltnix-fastfetch" ''
      if [ -n "''${KITTY_WINDOW_ID:-}" ] || [ "''${TERM:-}" = xterm-kitty ] ||
         [ "''${TERM:-}" = xterm-ghostty ] || [ "''${TERM_PROGRAM:-}" = ghostty ] ||
         [ "''${TERM_PROGRAM:-}" = WezTerm ]; then
        exec fastfetch "$@"
      elif [ -n "''${KONSOLE_VERSION:-}" ]; then
        # Sixel has no transparency, so put the logo on Konsole's own
        # background colour (from the active profile's colour scheme).
        find_file() {
          for d in "$HOME/.local/share/konsole" /run/current-system/sw/share/konsole; do
            [ -f "$d/$1" ] && { echo "$d/$1"; return; }
          done
        }
        prof=$(sed -n 's/^DefaultProfile=//p' "$HOME/.config/konsolerc" /etc/xdg/konsolerc 2>/dev/null | head -1)
        scheme=$(sed -n 's/^ColorScheme=//p' "$(find_file "''${prof:-none}")" 2>/dev/null | head -1)
        bg=$(awk -F= '/^\[Background\]/{f=1; next} /^\[/{f=0} f && $1=="Color"{print $2; exit}' \
             "$(find_file "''${scheme:-none}.colorscheme")" 2>/dev/null)
        logo=""
        if [ -n "$bg" ]; then
          cache="''${XDG_CACHE_HOME:-$HOME/.cache}/tltnix"
          logo="$cache/fastfetch-logo-$(echo "$bg" | tr -c '0-9\n' -).png"
          if [ ! -s "$logo" ]; then
            mkdir -p "$cache"
            ${pkgs.imagemagick}/bin/magick ${logoFile} -background "rgb($bg)" -flatten -alpha off "$logo" 2>/dev/null || logo=""
          fi
        fi
        if [ -n "$logo" ]; then
          exec fastfetch --logo-type sixel --logo "$logo" "$@"
        fi
        exec fastfetch --logo-type sixel "$@"
      else
        exec fastfetch --logo-type chafa "$@"
      fi
    '')
  ];

  programs.fastfetch = {
    enable = true;

    settings = {
      display = {
        color = {
          keys = "35";
          output = "95";
        };
        separator = " ➜  ";
      };

      logo = {
        source = logoFile;
        type = "kitty-direct";
        height = 10;
        width = 20;
        padding = {
          top = 2;
          left = 2;
        };
      };

      modules = [
        "break"
        {
          type = "os";
          key = "OS";
          keyColor = "31";
        }
        {
          type = "command";
          key = " ├  TLTnix ";
          keyColor = "31";
          text = "echo v" + import ../../../version.nix;
        }
        {
          type = "kernel";
          key = " ├  ";
          keyColor = "31";
        }
        {
          type = "packages";
          format = "{all}";
          key = " ├ 󰏖 ";
          keyColor = "31";
        }
        {
          type = "shell";
          key = " └  ";
          keyColor = "31";
        }
        "break"
        {
          type = "wm";
          key = "WM   ";
          keyColor = "32";
        }
        {
          type = "wmtheme";
          key = " ├ 󰉼 ";
          keyColor = "32";
        }
        {
          type = "icons";
          key = " ├ 󰀻 ";
          keyColor = "32";
        }
        {
          type = "cursor";
          key = " ├  ";
          keyColor = "32";
        }
        {
          type = "terminal";
          key = " ├  ";
          keyColor = "32";
        }
        {
          type = "terminalfont";
          format = "{name} {size}pt";
          key = " └  ";
          keyColor = "32";
        }
        "break"
        {
          type = "command";
          text = "sh ${./pc-name.sh}";
          key = "PC   ";
          keyColor = "33";
        }
        {
          type = "cpu";
          format = "{name} ({cores-logical})";
          key = " ├  ";
          keyColor = "33";
        }
        {
          type = "gpu";
          format = "{name}";
          key = " ├ 󰢮 ";
          keyColor = "33";
        }
        {
          type = "memory";
          key = " ├  ";
          keyColor = "33";
        }
        {
          type = "disk";
          format = "{size-used} / {size-total} ({size-percentage})";
          key = " ├ 󰋊 ";
          keyColor = "33";
        }
        {
          type = "monitor";
          format = "{width}x{height} @ {refresh-rate} Hz";
          key = " ├  ";
          keyColor = "33";
        }
        {
          type = "player";
          key = " ├ 󰥠 ";
          keyColor = "33";
        }
        {
          type = "media";
          key = " └ 󰝚 ";
          keyColor = "33";
        }
        "break"
        {
          type = "uptime";
          key = "   Uptime   ";
        }
      ];
    };
  };
}
