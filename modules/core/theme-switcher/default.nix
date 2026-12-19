# "TLTnix Theme" app: change the color scheme and Dark/Light any time after
# installing (same choices as the installer). See tltnix-theme.py.
{
  pkgs,
  lib,
  inputs,
  ...
}: let
  schemes = import ../../../themes/schemes.nix;
  catalog = pkgs.writeText "tltnix-theme-catalog.json" (builtins.toJSON (lib.mapAttrs (id: s:
    s
    // {
      file =
        if s.source == "builtin"
        then "${../../../themes/builtin}/${id}.json"
        else "${inputs.noctalia-palettes}/${s.name}/${s.name}.json";
    })
  schemes));
  previews = ../../../iso/calamares/branding/tltnix/images/schemes;
  python = pkgs.python3.withPackages (ps: [ps.pyside6]);

  tltnix-theme = pkgs.stdenvNoCC.mkDerivation {
    pname = "tltnix-theme";
    version = "1.0";
    dontUnpack = true;
    nativeBuildInputs = [pkgs.makeWrapper];
    installPhase = ''
      install -Dm755 ${./tltnix-theme.py} $out/libexec/tltnix-theme.py
      makeWrapper ${python}/bin/python3 $out/bin/tltnix-theme \
        --add-flags $out/libexec/tltnix-theme.py \
        --set TLTNIX_THEME_CATALOG ${catalog} \
        --set TLTNIX_THEME_PREVIEWS ${previews}
      install -Dm644 /dev/stdin $out/share/applications/tltnix-theme.desktop <<'DESKTOP'
      [Desktop Entry]
      Type=Application
      Name=TLTnix Theme
      GenericName=Color scheme
      Comment=Change the TLTnix color scheme and Dark/Light mode
      Exec=tltnix-theme
      Icon=preferences-desktop-color
      Categories=Settings;DesktopSettings;
      Keywords=theme;colors;color scheme;dark;light;
      DESKTOP
    '';
  };
in {
  environment.systemPackages = [tltnix-theme];
}
