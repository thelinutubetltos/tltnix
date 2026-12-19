# The TLTnix wallpaper set (wallpapers/tltnix, see CREDITS.md there),
# installed system-wide so every desktop's wallpaper picker finds it:
# KDE Plasma reads share/wallpapers, COSMIC and others share/backgrounds.
{pkgs, ...}: let
  tltnix-wallpapers = pkgs.runCommand "tltnix-wallpapers" {} ''
    mkdir -p $out/share/wallpapers/tltnix $out/share/backgrounds/tltnix
    cp ${../../wallpapers/tltnix}/*.jpg ${../../wallpapers/tltnix}/CREDITS.md $out/share/wallpapers/tltnix/
    for f in $out/share/wallpapers/tltnix/*.jpg; do ln -s "$f" $out/share/backgrounds/tltnix/; done
  '';
in {
  environment.systemPackages = [tltnix-wallpapers];
  environment.pathsToLink = ["/share/wallpapers" "/share/backgrounds"];
}
