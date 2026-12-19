# Default terminal and text editor, picked at install time in the host's
# variables.nix:
#   terminal = kitty | ghostty | alacritty | wezterm | konsole
#   editor   = kate | vscode | neovim
#   fileManager (see ../file-manager.nix)
# The chosen apps are installed (see modules/home/default.nix for the
# terminal/vscode modules) and set as the defaults below.
{
  pkgs,
  lib,
  host,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  terminal = vars.terminal or "kitty";
  editor = vars.editor or "neovim";
  desktop = vars.desktop or "hyprland";
  fileManager = import ../file-manager.nix vars;

  terminalDesktopId =
    {
      kitty = "kitty.desktop";
      ghostty = "com.mitchellh.ghostty.desktop";
      alacritty = "Alacritty.desktop";
      wezterm = "org.wezfurlong.wezterm.desktop";
      konsole = "org.kde.konsole.desktop";
    }.${
      terminal
    };

  editorInfo =
    {
      kate = {
        desktopId = "org.kde.kate.desktop";
        visual = "kate --block";
      };
      vscode = {
        desktopId = "code.desktop";
        visual = "code --wait";
      };
      neovim = {
        desktopId = "nvim.desktop";
        visual = "nvim";
      };
    }.${
      editor
    };

  textTypes = ["text/plain" "text/markdown" "text/x-log" "application/x-shellscript" "application/json" "application/xml" "text/x-nix"];
in {
  assertions = [
    {
      assertion = builtins.elem terminal ["kitty" "ghostty" "alacritty" "wezterm" "konsole"];
      message = "variables.nix: terminal must be kitty, ghostty, alacritty, wezterm or konsole (it is \"${terminal}\").";
    }
    {
      assertion = builtins.elem editor ["kate" "vscode" "neovim"];
      message = "variables.nix: editor must be kate, vscode or neovim (it is \"${editor}\").";
    }
  ];

  home.packages =
    lib.optional (terminal == "konsole") pkgs.kdePackages.konsole
    ++ lib.optional (editor == "kate") pkgs.kdePackages.kate;

  # GUI editor for git commit messages, crontab -e, etc. (EDITOR stays nvim
  # for plain terminal use.)
  home.sessionVariables.VISUAL = editorInfo.visual;

  # Open text files with the chosen editor (a host's mimeDefaultApps wins).
  xdg.mimeApps.defaultApplications =
    lib.genAttrs textTypes (_: lib.mkDefault [editorInfo.desktopId])
    // {
      # Folders open in the chosen file manager.
      "inode/directory" = lib.mkDefault [fileManager.desktopId];
    };

  # Default terminal for apps that follow the xdg-terminal-exec list (GLib,
  # COSMIC, launchers). Hyprland's Super+Enter uses `terminal` directly.
  xdg.configFile."xdg-terminals.list".text = terminalDesktopId + "\n";

  # KDE Plasma keeps its default terminal in kdeglobals, which Plasma itself
  # also writes, so set just these two keys instead of owning the file.
  home.activation.tltnixPlasmaTerminal = lib.mkIf (desktop == "plasma") (lib.hm.dag.entryAfter ["writeBoundary"] ''
    run ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file kdeglobals --group General --key TerminalApplication ${terminal}
    run ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file kdeglobals --group General --key TerminalService ${terminalDesktopId}
  '');
}
