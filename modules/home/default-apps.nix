# Default terminal and text editor, picked at install time in the host's
# variables.nix (resolved in ../apps.nix):
#   terminal = default | kitty | ghostty | alacritty | wezterm | konsole
#   editor   = default | kate | vscode | neovim
#   fileManager (see ../file-manager.nix)
# "default" is the desktop's own app (Konsole/Kate on Plasma, COSMIC
# Terminal/Edit, Xfce Terminal/Mousepad, GNOME Terminal/Xed on Cinnamon;
# kitty/Kate on the tiling desktops). The chosen apps are installed and set
# as the defaults below.
{
  pkgs,
  lib,
  host,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  apps = import ../apps.nix vars;
  inherit (apps) terminal editor;
  desktop = vars.desktop or "hyprland";
  fileManager = import ../file-manager.nix vars;
  terminalDesktopId = apps.terminalInfo.desktopId;
  editorInfo = apps.editorInfo;
  # Packages for terminals/editors that don't come with every desktop (the
  # tiling ones bring kitty through terminals/kitty.nix; ghostty, alacritty,
  # wezterm and VS Code have their own modules).
  extraPackages = {
    konsole = pkgs.kdePackages.konsole;
    cosmic-term = pkgs.cosmic-term;
    xfce4-terminal = pkgs.xfce4-terminal;
    gnome-terminal = pkgs.gnome-terminal;
    kate = pkgs.kdePackages.kate;
    cosmic-edit = pkgs.cosmic-edit;
    mousepad = pkgs.mousepad;
    xed = pkgs.xed-editor;
  };
  textTypes = ["text/plain" "text/markdown" "text/x-log" "application/x-shellscript" "application/json" "application/xml" "text/x-nix"];
in {
  assertions = [
    {
      assertion = builtins.elem terminal apps.terminalNames;
      message = "variables.nix: terminal must be default or one of ${lib.concatStringsSep ", " apps.terminalNames} (it is \"${terminal}\").";
    }
    {
      assertion = builtins.elem editor apps.editorNames;
      message = "variables.nix: editor must be default or one of ${lib.concatStringsSep ", " apps.editorNames} (it is \"${editor}\").";
    }
  ];

  home.packages =
    lib.optional (extraPackages ? ${terminal}) extraPackages.${terminal}
    ++ lib.optional (extraPackages ? ${editor}) extraPackages.${editor};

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
