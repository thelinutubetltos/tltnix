{
  config,
  pkgs,
  lib,
  username,
  profile,
  host,
  ...
}: let
  vars = import ../../../hosts/${host}/variables.nix;
  isHyprland = (vars.desktop or "hyprland") == "hyprland";
in {
  imports = [
    # freebuff coding agent wrapper; switched on per host with
    # `freebuffCliEnable` in hosts/<host>/variables.nix (which also enables nix-ld)
    ./freebuff-cli.nix
  ];

  programs.freebuff-cli.enable = vars.freebuffCliEnable or false;

  # Tools for every desktop
  home.packages =
    [
      (import ./hm-find.nix {inherit pkgs;})
      (import ./note.nix {inherit pkgs;})
      (import ./note-from-clipboard.nix {inherit pkgs;})
      (import ./nvidia-offload.nix {inherit pkgs;})
      # Cheatsheets viewer + parser
      (import ./cheatsheets-parser.nix {inherit pkgs;})
      (import ./qs-cheatsheets.nix {inherit config pkgs;})
      (import ./docs-parser.nix {inherit pkgs;})
      (import ./qs-docs.nix {inherit pkgs;})
      (import ./tcli.nix {
        inherit pkgs profile;
        backupFiles = [
          ".config/mimeapps.list.backup"
        ];
      })
    ]
    # Hyprland + Noctalia helpers (logout, launcher, screenshots, wallpapers,
    # drop-down terminal, ...); only on the Hyprland desktop.
    ++ lib.optionals isHyprland [
      (import ./emopicker9000.nix {inherit pkgs;})
      (import ./hypr-logout.nix {inherit pkgs;})
      (import ./keybinds.nix {inherit pkgs;})
      (import ./qs-keybinds.nix {inherit pkgs;})
      (import ./rofi-launcher.nix {inherit pkgs;})
      (import ./screenshootin.nix {inherit pkgs;})
      (import ./squirtle.nix {inherit pkgs;})
      (import ./task-waybar.nix {inherit pkgs;})
      (import ./DropTerminal.nix {inherit pkgs;})
      (import ./hypr-minimize.nix {inherit pkgs;})
      (import ./wallsetter.nix {
        inherit pkgs;
        inherit username;
      })
      (import ./web-search.nix {inherit pkgs;})
      # QuickShell scripts
      (import ./qs-vid-wallpapers.nix {inherit pkgs;})
      (import ./qs-vid-wallpapers-apply.nix {inherit pkgs;})
      (import ./qs-vid-wallpapers-watchdog.nix {inherit pkgs;})
      (import ./qs-wallpapers.nix {inherit pkgs;})
      (import ./qs-wallpapers-apply.nix {inherit pkgs;})
      (import ./qs-wallpapers-restore.nix {inherit pkgs;})
      (import ./qs-wlogout.nix {inherit pkgs;})
      (import ./hyprland-float-all.nix {inherit pkgs;})
      (import ./hyprland-change-layout.nix {inherit pkgs;})
      (import ./launch-nwg-menu.nix {inherit pkgs;})
      (import ./hyprland-dock.nix {inherit pkgs;})
      (import ./restart.noctalia.nix {inherit pkgs;})
    ];

  xdg.desktopEntries.dropterminal = lib.mkIf isHyprland {
    name = "Drop Terminal";
    comment = "Dropdown terminal (Hyprland)";
    exec = "DropTerminal";
    terminal = false;
    type = "Application";
    icon = "kitty";
    settings.StartupWMClass = "dropterminal";
    categories = ["System" "Utility" "TerminalEmulator"];
  };
}
