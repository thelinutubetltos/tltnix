# The TLTnix logo as a system icon (`tltnix`), used for the start/launcher
# buttons, and who TLTnix comes from, in "About this system" pages
# (os-release, and Plasma's About page).
{pkgs, ...}: let
  credit = "Offered, customized and created by The Linux Tube";
  website = "https://github.com/thelinutubetltos/tltnix";
  icons = pkgs.runCommand "tltnix-icons" {} ''
    for s in 16 24 32 48 64 128 256 512; do
      install -Dm644 ${../../assets/branding}/tltnix-icon-$s.png $out/share/icons/hicolor/''${s}x$s/apps/tltnix.png
    done
    install -Dm644 ${../../assets/branding/tltnix-icon.svg} $out/share/icons/hicolor/scalable/apps/tltnix.svg
    install -Dm644 ${../../assets/branding/tltnix-icon.svg} $out/share/pixmaps/tltnix.svg
  '';
in {
  environment.systemPackages = [icons];
  system.nixos.extraOSReleaseArgs = {
    LOGO = "tltnix";
    VENDOR_NAME = "The Linux Tube";
    VENDOR_URL = website;
    HOME_URL = website;
    SUPPORT_URL = "${website}/issues";
    BUG_REPORT_URL = "${website}/issues";
    VARIANT = credit;
  };

  # Plasma: System Settings > About this System.
  environment.etc."xdg/kcm-about-distrorc".text = ''
    [General]
    LogoPath=${icons}/share/icons/hicolor/256x256/apps/tltnix.png
    Website=${website}
    Variant=${credit}
  '';
}
