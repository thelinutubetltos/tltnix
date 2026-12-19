# Mirror the desktop wallpaper chosen in Noctalia to the SDDM login screen.
# Noctalia stores the current wallpaper in ~/.local/state/noctalia/settings.toml;
# whenever that file changes we copy (as JPEG) the image to the path that
# modules/core/sddm.nix uses as the SDDM background.
{
  pkgs,
  config,
  ...
}: let
  settings = "${config.home.homeDirectory}/.local/state/noctalia/settings.toml";
  target = "/var/lib/sddm-wallpaper/current.jpg";
  getPath = pkgs.writeText "noctalia-wallpaper-path.py" ''
    import sys, tomllib
    with open(sys.argv[1], "rb") as f:
        w = tomllib.load(f).get("wallpaper", {})
    for key in ("last", "default"):
        p = w.get(key, {}).get("path")
        if p:
            print(p)
            break
  '';
  sync = pkgs.writeShellScript "sddm-wallpaper-sync" ''
    set -euo pipefail
    [ -f "${settings}" ] || exit 0
    src=$(${pkgs.python3}/bin/python3 -I ${getPath} "${settings}")
    [ -n "$src" ] && [ -f "$src" ] || exit 0
    stamp="${target}.src"
    if [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$src" ] && [ "$src" -ot "${target}" ]; then
      exit 0
    fi
    tmp=$(mktemp /var/lib/sddm-wallpaper/.new-XXXXXX.jpg)
    ${pkgs.imagemagick}/bin/magick "$src[0]" -auto-orient -quality 92 "$tmp"
    chmod 0644 "$tmp"
    mv -f "$tmp" "${target}"
    printf '%s' "$src" > "$stamp"
    echo "SDDM wallpaper set to $src"
  '';
in {
  systemd.user.services.sddm-wallpaper-sync = {
    Unit.Description = "Copy Noctalia wallpaper to the SDDM login screen";
    Service = {
      Type = "oneshot";
      ExecStart = "${sync}";
    };
    Install.WantedBy = ["default.target"];
  };
  systemd.user.paths.sddm-wallpaper-sync = {
    Unit.Description = "Watch Noctalia settings for wallpaper changes";
    Path.PathChanged = settings;
    Install.WantedBy = ["default.target"];
  };
}
