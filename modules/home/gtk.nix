# Papirus is the TLTnix icon set on every desktop: Papirus-Dark in Dark mode,
# Papirus-Light in Light mode (`theme` in variables.nix).
{
  pkgs,
  lib,
  host,
  ...
}: let
  dark = ((import ../../hosts/${host}/variables.nix).theme or "dark") == "dark";
  preferDark =
    if dark
    then 1
    else 0;
in {
  gtk = {
    gtk4.theme = lib.mkForce null;
    iconTheme = {
      name =
        if dark
        then "Papirus-Dark"
        else "Papirus-Light";
      package = pkgs.papirus-icon-theme;
    };
    gtk3.extraConfig.gtk-application-prefer-dark-theme = preferDark;
    gtk4.extraConfig.gtk-application-prefer-dark-theme = preferDark;
  };
}
