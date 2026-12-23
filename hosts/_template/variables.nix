# Settings for this machine. The installer filled these in; change any of
# them and run `rebuild` to apply.
{
  # Who and what this machine is
  username = "@USERNAME@";
  profile = "@PROFILE@"; # GPU: amd, nvidia, nvidia-laptop, amd-nvidia-hybrid, intel, vm

  # Desktop, default terminal and text editor
  desktop = "@DESKTOP@"; # hyprland, niri, sway, plasma, cosmic, xfce, cinnamon
  theme = "@THEME@"; # dark or light
  colorScheme = "@COLORSCHEME@"; # see themes/schemes.nix for all of them
  terminal = "@TERMINAL@"; # default (the desktop's own), kitty, ghostty, alacritty, wezterm, konsole
  editor = "@EDITOR@"; # default (the desktop's own), kate, vscode, neovim

  # Region
  timeZone = "@TIMEZONE@";
  locale = "@LOCALE@";
  keyboardLayout = "@KBLAYOUT@";
  keyboardVariant = "@KBVARIANT@";
  consoleKeyMap = "@CONSOLEKEYMAP@";

  # Local AI (Ollama + chat page at http://localhost:8080)
  localAI = @LOCALAI@; # includes private web search
  localAIImages = @LOCALAIIMAGES@; # image generation (~7 GB of models)

  # Git name/email used for your commits
  gitUsername = "@FULLNAME@"; # also your display name on the login screen
  gitEmail = "";

  displayManager = "sddm"; # sddm (graphical) or tui (text login)
  barChoice = "noctalia";
  clock24h = false;
  browser = "@BROWSER@"; # firefox, vivaldi, brave, google-chrome, chromium, zen
  fileManager = "@FILEMANAGER@"; # default (the desktop's own), thunar, dolphin, nautilus, nemo, luciole
  printEnable = true;
  # Daily check for TLTnix updates (security fixes, new features).
  autoUpdates = true;
  # Let a trusted helper connect through Tailscale: `tltnix-remote-help on`.
  remoteHelp = false;
  # Unlock with a fingerprint (the installer turns this on when it finds a
  # supported reader). Record a finger in System Settings > Users.
  fingerprint = @FINGERPRINT@;
  desktopBadge = true; # TLTnix badge on the desktop over any wallpaper (Noctalia desktops)
  thunarEnable = false; # also add Thunar next to your file manager
  enableNFS = false;

  # Extra apps (true/false). Your default terminal and editor above are
  # installed automatically; these add more.
  tmuxEnable = false;
  alacrittyEnable = false;
  weztermEnable = false;
  ghosttyEnable = false;
  vscodeEnable = false;
  helixEnable = false;
  doomEmacsEnable = false;
  freebuffCliEnable = false;

  # Monitors (Hyprland), one per line, e.g.
  #   monitor=HDMI-A-1,1920x1080@60,auto,1
  extraMonitorSettings = "";

  # Only for laptops with two GPUs (PRIME); check with `lspci`
  intelID = "PCI:0:2:0";
  amdgpuID = "PCI:5:0:0";
  nvidiaID = "PCI:1:0:0";

  # Wallpaper (also sets the color theme)
  stylixImage = ../../wallpapers/tltnix/tltnix-ridges.jpg;
  waybarChoice = ../../modules/home/waybar/waybar-jak-catppuccin.nix;
  animChoice = ../../modules/home/hyprland/animations-ml4w-classic.nix;

  hostId = "@HOSTID@";
}
