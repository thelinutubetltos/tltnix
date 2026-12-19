{host, ...}: let
  vars = import ../../hosts/${host}/variables.nix;
  inherit
    (vars)
    alacrittyEnable
    barChoice
    ghosttyEnable
    tmuxEnable
    waybarChoice
    weztermEnable
    vscodeEnable
    helixEnable
    doomEmacsEnable
    ;
  # Select bar module based on barChoice
  barModule =
    if barChoice == "noctalia"
    then ./noctalia.nix
    else waybarChoice;
  desktop = vars.desktop or "hyprland";
  # The chosen default terminal/editor is always installed (default-apps.nix).
  terminal = vars.terminal or "kitty";
  editor = vars.editor or "neovim";
in {
  imports =
    [
      ./bash.nix
      ./bashrc-personal.nix
      ./python.nix
      ./cli/bat.nix
      ./cli/btop.nix
      #./cli/bottom.nix # removed 2026-12-15
      ./cli/cava.nix
      ./emoji.nix
      ./eza.nix
      ./fastfetch
      ./cli/fzf.nix
      ./cli/gh.nix
      ./cli/ghee.nix
      ./cli/git.nix
      ./gtk.nix
      ./cli/htop.nix
      ./terminals/kitty.nix
      ./cli/lazygit.nix
      #./obs-studio.nix # removed 2026-12-15, OBS is the Flatpak
      #./editors/nvf.nix
      ./editors/nixvim.nix
      ./editors/nano.nix
      ./scripts
      ./scripts/gemini-cli.nix
      ./stylix.nix
      ./swappy.nix
      ./tealdeer.nix
      ./virtmanager.nix
      ./wallpapers-seed.nix
      ./default-apps.nix
      ./web-apps.nix
      ./xdg.nix
      ./yazi
      #./zen-browser.nix
      ./zoxide.nix
      ./zsh
    ]
    # The tltnix Hyprland desktop: compositor, Noctalia shell, launcher,
    # notifications, logout menu. Left out on Plasma and COSMIC.
    ++ (
      if desktop == "hyprland"
      then [
        ./hyprland
        ./overview.nix
        ./rofi
        ./qt.nix
        ./swaync.nix
        barModule
        ./sddm-wallpaper-sync.nix
        ./wlogout
      ]
      else []
    )
    # Niri and Sway: the same Noctalia shell as Hyprland.
    ++ (
      if desktop == "niri" || desktop == "sway"
      then [
        ./${desktop}.nix
        ./qt.nix
        barModule
        ./sddm-wallpaper-sync.nix
      ]
      else []
    )
    ++ (
      if desktop == "cosmic"
      then [./cosmic-theme.nix]
      else []
    )
    ++ (
      if desktop == "xfce" || desktop == "cinnamon"
      then [./classic-desktop.nix]
      else []
    )
    ++ (
      if helixEnable
      then [./editors/evil-helix.nix]
      else []
    )
    ++ (
      if vscodeEnable || editor == "vscode"
      then [./editors/vscode.nix]
      else []
    )
    ++ (
      if doomEmacsEnable
      then [
        ./editors/doom-emacs-install.nix
        ./editors/doom-emacs.nix
      ]
      else []
    )
    ++ (
      if weztermEnable || terminal == "wezterm"
      then [./terminals/wezterm.nix]
      else []
    )
    ++ (
      if ghosttyEnable || terminal == "ghostty"
      then [./terminals/ghostty.nix]
      else []
    )
    ++ (
      if tmuxEnable
      then [./terminals/tmux.nix]
      else []
    )
    ++ (
      if alacrittyEnable || terminal == "alacritty"
      then [./terminals/alacritty.nix]
      else []
    );
}
