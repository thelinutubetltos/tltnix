# TLTnix changes

Installed PCs get these through **TLTnix Update** (start menu); a
notification appears when one is ready.

## 1.0.21
- New file manager choice on Hyprland, Niri and Sway: **Luciole**, made by
  the Noctalia developers (installer Apps page, or `fileManager =
  "luciole";` in variables.nix).
- **Displays** (start menu) on Hyprland: a simple screen settings app for
  resolution, refresh rate, size (scaling), rotation and where each screen
  sits. Changes are undone after 15 seconds unless you keep them.
  nwg-displays is no longer installed on Hyprland.
- **NVIDIA GPU Starter / Stopper** (start menu) on laptops with two
  graphics chips: type an app's name to run it on the NVIDIA card, and
  stop those apps again.
- The TLTnix badge now shows on the desktop over any wallpaper (bottom
  right, sized for each screen) on Hyprland, Niri and Sway, without
  changing the picture. `desktopBadge = false;` in variables.nix hides it.
- Six new TLTnix wallpapers: Nebula, Horizon, Planet, Hexfield, Moonlit
  Sea and Dunes.
- NVIDIA laptops: the Intel video driver is now installed too, so videos
  play with hardware decoding on the Intel chip (better battery). mpv uses
  hardware decoding.
- Firmware updates (fwupd) and Thunderbolt device approval (bolt) are on
  for real PCs.
- Noctalia desktops: only one Bluetooth icon (blueman's tray icon is
  hidden; Noctalia has its own Bluetooth button).

## 1.0.20
- COSMIC: Qt apps (TLTnix Update, TLTnix Theme, KDE apps) now follow the
  color scheme too, instead of plain light gray.

## 1.0.19
- COSMIC: fixed a missing wallpaper (plain dark background) on new
  installs. Existing COSMIC installs get the TLTnix wallpaper back with
  this update, unless you picked your own.

## 1.0.18
- The full desktops (KDE Plasma, COSMIC, Xfce, Cinnamon) now use their own
  terminal, text editor and file manager, made to work together: Konsole/
  Kate/Dolphin, COSMIC Terminal/Edit/Files, Xfce Terminal/Mousepad/Thunar,
  GNOME Terminal/Xed/Nemo. The installer's new "Apps" page only offers a
  choice on Hyprland, Niri and Sway, which come with none. (`terminal` and
  `editor` = "default" in variables.nix; existing installs keep their picks.)
- Qt apps (TLTnix Update, TLTnix Theme, KDE apps) now follow the color
  scheme on Niri, Sway, Xfce and Cinnamon too, instead of plain light gray.
- Cinnamon shows the TLT logo on the menu button right after the first
  login (it only appeared after logging in a second time).
- Fixed `ls <folder>` failing with "invalid value ... for --hyperlink".
- Hyprland, Niri and Sway now get the usual Desktop, Documents, Downloads,
  Music, Videos (etc.) folders in the home folder, like the other desktops.
- The TLTnix package repo: everything TLTnix adds that NixOS doesn't
  provide (themes, wallpapers, its own apps) now comes pre-built and signed,
  so installs and updates download it instead of building it.

## 1.0.17
- Installer: usernames that are also shell command names (test, echo, cat,
  time, ...) are refused on the Users page. They made the install fail at
  the very end.
- KDE Plasma now uses the wallpaper chosen in variables.nix (stylixImage),
  like every other desktop, instead of always the theme's default.

## 1.0.16
- Password windows (updates, TLTnix Theme) now ask for the fingerprint
  first: just swipe. Typing the password works after 10 seconds or 3 failed
  swipes. (Plasma's password window can't send an empty password, so the
  "Enter, then swipe" way didn't work there.)

## 1.0.15
- README: fingerprint unlock, remote help, Roll back menu and versions.

## 1.0.14
- Fingerprint unlock (`fingerprint = true;`; new installs turn it on when
  they find a supported reader). Lock screen: password or finger. Login
  screen and password prompts: type the password, or press Enter with it
  empty and then swipe. Record a finger in System Settings > Users >
  Configure Fingerprint Authentication.

## 1.0.13
- Webcam fix: the OBS virtual camera no longer shows up as a black "Dummy
  video device" (it was the first camera, so Messenger, browsers and camera
  apps could pick it instead of the real webcam). It now appears as "OBS
  Virtual Camera", and only while OBS is using it. Restart to apply.
- TLTnix Update also asks for a restart when an update changes driver
  settings.

## 1.0.12
- Remote help (optional, off by default): run `tltnix-remote-help on` in a
  terminal to let someone you trust connect to this PC from anywhere to
  help, through Tailscale (private and encrypted, nothing opened to the
  internet, no passwords). `tltnix-remote-help off` turns it off.

## 1.0.11
- The exact TLTnix version is shown everywhere: in fastfetch when a
  terminal opens, and in TLTnix Update ("TLTnix 1.0.11 is up to date",
  "Update available: TLTnix 1.0.10 → 1.0.11").

## 1.0.10
- The TLT logo in Konsole no longer sits in a black box: it is drawn on
  the terminal's own background colour.

## 1.0.9
- Fixed "Gi=0;ENOTSUPPORTED:" appearing in the prompt when opening a
  terminal in Konsole (and other terminals without kitty's image support):
  the startup logo is now drawn the way each terminal supports.

## 1.0.8
- Fixed updates (and Home Manager at startup) failing on Plasma with
  "~/.gtkrc-2.0.backup would be clobbered": Plasma rewrites that file at
  every login, so TLTnix's GTK 2 settings now live in
  ~/.config/gtk-2.0/gtkrc instead. Old backups are also replaced now
  rather than stopping an update.
- The "Updates available" notification now stays on screen until it's
  clicked or closed, and comes back 2 minutes after every login (and daily)
  until the update is installed.
- If an update fails partway through, TLTnix Update now also switches the
  running system back to the version you had, so nothing is changed.

## 1.0.7
- Simpler startup menu: just TLTnix plus "Roll back 1" and "Roll back 2"
  (the two versions before it, with their dates), shown for 10 seconds.

## 1.0.6
- Added this changelog.

## 1.0.5
- TLTnix Update only asks for a restart when an update needs one (a new
  kernel); otherwise everything is ready to use right away.

## 1.0.4
- TLTnix Update: a Restart now button after an update.

## 1.0.3
- TLTnix Update: the button says Done after updating and closes the window.

## 1.0.2
- Fixed updates failing with "Failed to fetch git repository".
- TLTnix Theme can no longer hit the same error.
- The installer keeps the executable flag on scripts.

## 1.0.1
- Restored the executable flag on scripts.

## 1.0
- First release.
