# The TLTnix installer ISO: a KDE Plasma live session that starts the TLTnix
# Calamares installer. Build it with:
#   nix build .#nixosConfigurations.tltnix-iso.config.system.build.isoImage
{
  lib,
  pkgs,
  tltnixSrc,
  ...
}: let
  version = import ../version.nix;
in {
  # Use the TLTnix Calamares config/branding/install module instead of the
  # NixOS one; calamares-nixos is wrapped around whatever this points to.
  nixpkgs.overlays = [
    (final: prev: {
      calamares-nixos-extensions = final.callPackage ./calamares/package.nix {};
    })
  ];

  system.nixos.distroName = "TLTnix";
  image.baseName = lib.mkForce "tltnix-${version}-x86_64";
  isoImage.volumeID = lib.mkForce "TLTNIX_${builtins.replaceStrings ["."] ["_"] version}";
  isoImage.appendToMenuLabel = " Live / Installer";
  isoImage.grubTheme = null;
  isoImage.efiSplashImage = ./splash/efi-background.png;
  isoImage.splashImage = ./splash/bios-boot.png;

  # The TLTnix flake the installer copies to ~/tltnix on the new system
  # (only the distro: hosts/_template, no personal hosts or wallpapers).
  environment.etc."tltnix-src".source = tltnixSrc;
  # Supported fingerprint readers, for the installer's detection.
  environment.etc."tltnix-libfprint.hwdb".source = "${pkgs.libfprint}/lib/udev/hwdb.d/60-autosuspend-libfprint-2.hwdb";

  # The live desktop wears the TLTnix theme too.
  # The live desktop wears the TLTnix theme too; the installer downloads from
  # the same package sources as installed systems (incl. the TLTnix repo).
  imports = [../modules/core/plasma-theme.nix ../modules/core/branding.nix ../modules/core/cachix.nix];
  # No NixOS manual icon on the live desktop.
  systemd.tmpfiles.settings."10-installer-desktop"."/home/nixos/Desktop/nixos-manual.desktop" = lib.mkForce {};

  nix.settings.experimental-features = ["nix-command" "flakes"];
  nixpkgs.config.allowUnfree = true;

  environment.systemPackages = with pkgs; [
    git
    pciutils
  ];
}
