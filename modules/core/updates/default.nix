# TLTnix updates for installed computers (`autoUpdates = true;` in
# variables.nix; the installer sets it). Once a day a check compares
# ~/tltnix with the public TLTnix release and, when there's an update, shows a
# notification; "Update" opens the TLTnix Update window, which installs it with
# one click (tltnix-update.sh). Flatpak apps update themselves daily too.
{
  pkgs,
  lib,
  host,
  username,
  ...
}: let
  vars = import ../../../hosts/${host}/variables.nix;
  enable = vars.autoUpdates or false;
  repo = "https://github.com/thelinutubetltos/tltnix.git";
  python = pkgs.python3.withPackages (ps: [ps.pyside6]);
  tools = pkgs.stdenvNoCC.mkDerivation {
    pname = "tltnix-updater";
    version = "1.0";
    dontUnpack = true;
    nativeBuildInputs = [pkgs.makeWrapper];
    installPhase = ''
      install -Dm755 ${./tltnix-update.sh} $out/libexec/tltnix-update
      install -Dm755 ${./tltnix-update-root.sh} $out/libexec/tltnix-update-root
      makeWrapper $out/libexec/tltnix-update $out/bin/tltnix-update \
        --set TLTNIX_ROOT_HELPER $out/libexec/tltnix-update-root \
        --set TLTNIX_HOST ${host} --set TLTNIX_REPO ${repo} \
        --set TLTNIX_FLAKE /home/${username}/tltnix \
        --prefix PATH : ${lib.makeBinPath [pkgs.git pkgs.coreutils pkgs.libnotify]}:/run/wrappers/bin:/run/current-system/sw/bin
      install -Dm755 ${./tltnix-updater.py} $out/libexec/tltnix-updater.py
      makeWrapper ${python}/bin/python3 $out/bin/tltnix-updater \
        --add-flags $out/libexec/tltnix-updater.py --prefix PATH : $out/bin
      install -Dm644 /dev/stdin $out/share/applications/tltnix-updater.desktop <<'DESKTOP'
      [Desktop Entry]
      Type=Application
      Name=TLTnix Update
      Comment=Install TLTnix updates and security fixes
      Exec=tltnix-updater
      Icon=tltnix
      Categories=System;Settings;
      Keywords=update;upgrade;security;
      DESKTOP
    '';
  };
in
  lib.mkIf enable {
    environment.systemPackages = [tools];

    # Daily check (and a few minutes after login), as the user, so the
    # notification shows on their desktop.
    systemd.user.services.tltnix-update-check = {
      description = "Check for TLTnix updates";
      unitConfig.ConditionUser = username;
      serviceConfig = {
        Type = "simple";
        ExecStart = "${tools}/bin/tltnix-update check --notify";
      };
      path = [tools];
    };
    systemd.user.timers.tltnix-update-check = {
      unitConfig.ConditionUser = username;
      wantedBy = ["timers.target"];
      timerConfig = {
        # A reminder shortly after every login, and daily while logged in,
        # until the update is installed.
        OnStartupSec = "2min";
        OnUnitActiveSec = "1d";
        Persistent = true;
      };
    };

    services.flatpak.update.auto = {
      enable = true;
      onCalendar = "daily";
    };
  }
