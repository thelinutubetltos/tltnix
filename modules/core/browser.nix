# The web browser picked at install time: `browser = "<name>";` in the
# host's variables.nix. Options: firefox, vivaldi, brave, google-chrome,
# chromium, zen. Super+W opens it (see modules/home/hyprland/binds.nix).
{
  pkgs,
  lib,
  inputs,
  host,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  browser = vars.browser or "firefox";
  packages = {
    vivaldi = pkgs.vivaldi;
    brave = pkgs.brave;
    google-chrome = pkgs.google-chrome;
    chromium = pkgs.chromium;
    zen = inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default;
  };
in {
  programs.firefox.enable = browser == "firefox";
  environment.systemPackages = lib.optional (packages ? ${browser}) packages.${browser};
}
