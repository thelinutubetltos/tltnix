# The terminal and text editor picked at install time (`terminal` and
# `editor` in the host's variables.nix). "default" means the desktop's own:
# the full desktops (Plasma, COSMIC, Xfce, Cinnamon) come with a terminal and
# editor made for them, so the installer only offers a choice on the tiling
# desktops (Hyprland, Niri, Sway), where "default" means kitty and Kate.
# Shared by the home modules (default-apps.nix, imports, keybinds) like
# file-manager.nix is for the file manager.
vars: let
  desktop = vars.desktop or "hyprland";
  pick = choice: table:
    if choice == "default"
    then table.${desktop} or table.hyprland
    else choice;
  terminal = pick (vars.terminal or "default") {
    hyprland = "kitty";
    plasma = "konsole";
    cosmic = "cosmic-term";
    xfce = "xfce4-terminal";
    cinnamon = "gnome-terminal";
  };
  editor = pick (vars.editor or "default") {
    hyprland = "kate";
    plasma = "kate";
    cosmic = "cosmic-edit";
    xfce = "mousepad";
    cinnamon = "xed";
  };
  terminals = {
    kitty = {
      command = "kitty";
      desktopId = "kitty.desktop";
    };
    ghostty = {
      command = "ghostty";
      desktopId = "com.mitchellh.ghostty.desktop";
    };
    alacritty = {
      command = "alacritty";
      desktopId = "Alacritty.desktop";
    };
    wezterm = {
      command = "wezterm";
      desktopId = "org.wezfurlong.wezterm.desktop";
    };
    konsole = {
      command = "konsole";
      desktopId = "org.kde.konsole.desktop";
    };
    cosmic-term = {
      command = "cosmic-term";
      desktopId = "com.system76.CosmicTerm.desktop";
    };
    xfce4-terminal = {
      command = "xfce4-terminal";
      desktopId = "xfce4-terminal.desktop";
    };
    gnome-terminal = {
      command = "gnome-terminal";
      desktopId = "org.gnome.Terminal.desktop";
    };
  };
  # visual: the command git, crontab -e etc. use; it must wait until the file
  # is closed, so editors without a "wait" option fall back to nvim there.
  editors = {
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
    cosmic-edit = {
      desktopId = "com.system76.CosmicEdit.desktop";
      visual = "nvim";
    };
    mousepad = {
      desktopId = "org.xfce.mousepad.desktop";
      visual = "nvim";
    };
    xed = {
      desktopId = "org.x.editor.desktop";
      visual = "nvim";
    };
  };
in {
  inherit terminal editor;
  terminalNames = builtins.attrNames terminals;
  editorNames = builtins.attrNames editors;
  terminalInfo = terminals.${terminal} or {
    command = terminal;
    desktopId = "${terminal}.desktop";
  };
  editorInfo = editors.${editor} or {
    desktopId = "${editor}.desktop";
    visual = "nvim";
  };
}
