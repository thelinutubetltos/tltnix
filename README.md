# TLTnix

**Offered, customized and created by The Linux Tube.**

TLTnix is a ready-to-use Linux desktop built on NixOS. You install it like any
other distro (download the ISO, click through the installer), but under the hood
your whole system is described by a few readable files in `~/tltnix`, so it can
be rebuilt exactly, updated safely and rolled back from the boot menu if
anything ever goes wrong.

## What you choose in the installer

- **Desktop:** Hyprland, Niri or Sway (tiling, with the Noctalia shell),
  KDE Plasma, COSMIC, Xfce or Cinnamon
- **Look:** Dark or Light, and any of 135 color schemes (change them any time
  with the *TLTnix Theme* app)
- **Apps:** your terminal, editor, browser and file manager
- **Graphics:** detected automatically (AMD, NVIDIA, Intel, laptops with two GPUs)
- **Local AI (optional):** a private ChatGPT-style assistant with web search
  and image generation that runs on your own computer

Every install also includes an app store (Flathub), Facebook and Messenger in
the app menu, and the TLTnix wallpapers.

## Updates

TLTnix checks for updates once a day and shortly after you log in. When there
is one, an *Updates available* notification stays on screen until you act on
it; click **Update**, then **Update now**, and enter your password (or use
your fingerprint). Updates include security fixes from NixOS and new TLTnix
features, and only ask for a restart when one is really needed. If an update
fails, everything is put back as it was. **TLTnix Update** in the app menu
shows your version and what's new; see `CHANGELOG.md` for every release.

If an update ever causes trouble, restart and pick **Roll back 1** in the
startup menu to go back to the version before it.

## Fingerprint unlock

On laptops with a supported fingerprint reader, the installer turns this on.
Record a finger in **System Settings → Users → Configure Fingerprint
Authentication**. On the lock screen, swipe your finger or type your password.
At the login screen and password prompts, type your password, or press Enter
with it empty and then swipe.

## Remote help

Someone you trust can help you from anywhere: run `tltnix-remote-help on` in a
terminal and log in to Tailscale with the same account as your helper. It is a
private, encrypted connection with nothing opened to the internet and no
password to guess. `tltnix-remote-help off` turns it off again.

## Changing your system

Your settings live in `~/tltnix/hosts/<your computer>/variables.nix`; extra
programs go in `host-packages.nix` next to it. Edit, then run `rebuild` in a
terminal.

## Credits

TLTnix started from [ZaneyOS](https://gitlab.com/Zaney/zaneyos) by Tyler
Kelley. Color schemes come from the [Noctalia](https://github.com/noctalia-dev)
project; wallpaper credits are in `wallpapers/tltnix/CREDITS.md`.
Licensed under the MIT License (see `LICENSE.md`).
