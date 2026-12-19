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

TLTnix checks for updates once a day. When there is one, you get an
*Updates available* notification; click **Update** and enter your password.
Updates include security fixes from NixOS and new TLTnix features. If an
update ever causes trouble, restart and pick the previous version in the boot
menu.

## Changing your system

Your settings live in `~/tltnix/hosts/<your computer>/variables.nix`; extra
programs go in `host-packages.nix` next to it. Edit, then run `rebuild` in a
terminal.

## Credits

TLTnix started from [ZaneyOS](https://gitlab.com/Zaney/zaneyos) by Tyler
Kelley. Color schemes come from the [Noctalia](https://github.com/noctalia-dev)
project; wallpaper credits are in `wallpapers/tltnix/CREDITS.md`.
Licensed under the MIT License (see `LICENSE.md`).
