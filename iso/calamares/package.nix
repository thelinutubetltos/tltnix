# TLTnix's Calamares configuration, branding and install module. Replaces
# calamares-nixos-extensions (which it is based on, MIT) via an overlay in
# iso/default.nix, so calamares-nixos picks it up.
{
  stdenv,
  glibcLocales,
}:
stdenv.mkDerivation {
  pname = "calamares-tltnix-extensions";
  version = import ../../version.nix;
  src = ./.;
  installPhase = ''
    runHook preInstall
    mkdir -p $out/{etc,lib,share}/calamares
    cp -r modules $out/lib/calamares/
    cp -r config/* $out/etc/calamares/
    cp -r branding $out/share/calamares/
    substituteInPlace $out/etc/calamares/settings.conf --replace-fail @out@ $out
    substituteInPlace $out/etc/calamares/modules/locale.conf --replace-fail @glibcLocales@ ${glibcLocales}
    runHook postInstall
  '';
}
