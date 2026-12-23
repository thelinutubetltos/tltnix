# NVIDIA GPU Starter / Stopper: start an app on the NVIDIA chip of a hybrid
# laptop (nvidia-offload) by name, and stop apps running there. Installed with
# PRIME offload (nvidia-prime-drivers.nix, nvidia-amd-hybrid.nix).
{pkgs}: let
  python = pkgs.python3.withPackages (ps: [ps.pyside6]);
in
  pkgs.stdenvNoCC.mkDerivation {
    pname = "tltnix-nvidia-run";
    version = "1.0";
    dontUnpack = true;
    nativeBuildInputs = [pkgs.makeWrapper];
    installPhase = ''
      install -Dm755 ${./tltnix-nvidia-run.py} $out/libexec/tltnix-nvidia-run.py
      makeWrapper ${python}/bin/python3 $out/bin/tltnix-nvidia-run \
        --add-flags $out/libexec/tltnix-nvidia-run.py
      install -Dm644 /dev/stdin $out/share/applications/tltnix-nvidia-run.desktop <<'DESKTOP'
      [Desktop Entry]
      Type=Application
      Name=NVIDIA GPU Starter
      Comment=Start a game or heavy app on the NVIDIA graphics chip
      Exec=tltnix-nvidia-run
      Icon=nvidia
      Categories=System;Utility;
      Keywords=nvidia;gpu;graphics;offload;prime;game;
      DESKTOP
      install -Dm644 /dev/stdin $out/share/applications/tltnix-nvidia-stop.desktop <<'DESKTOP'
      [Desktop Entry]
      Type=Application
      Name=NVIDIA GPU Stopper
      Comment=Stop apps running on the NVIDIA graphics chip
      Exec=tltnix-nvidia-run --stop
      Icon=nvidia
      Categories=System;Utility;
      Keywords=nvidia;gpu;graphics;offload;prime;stop;kill;
      DESKTOP
    '';
  }
