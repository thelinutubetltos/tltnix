{pkgs}:
pkgs.writeShellScriptBin "hyprland-change-layout" ''
  #!/usr/bin/env bash
  set -euo pipefail

  layouts=(dwindle master scrolling monocle)

  get_layout() {
    ${pkgs.hyprland}/bin/hyprctl -j getoption general:layout | ${pkgs.jq}/bin/jq -r '.str'
  }

  next_layout() {
    local current="$1"
    local i
    for i in "''${!layouts[@]}"; do
      if [[ "''${layouts[i]}" == "$current" ]]; then
        echo "''${layouts[((i + 1) % ''${#layouts[@]})]}"
        return
      fi
    done
    echo "''${layouts[0]}"
  }

  # Hyprland 0.57 rejects `hyprctl keyword`; set the option through Lua.
  # The old version also rebound Super+J/K/O and Super+Shift+M here, which
  # clobbered personal binds (K = Kdenlive, O = OBS), so it no longer touches binds.
  set_layout() {
    local target="$1"
    case "$target" in
    dwindle|master|scrolling|monocle) ;;
    *)
      echo "Unknown layout: $target" >&2
      return 1
      ;;
    esac
    ${pkgs.hyprland}/bin/hyprctl eval "hl.config({ general = { layout = '$target' } })" >/dev/null
    ${pkgs.libnotify}/bin/notify-send -e -u low "''${target^} Layout" || true
  }

  current="$(get_layout)"
  arg="''${1:-toggle}"

  case "$arg" in
  init)
    set_layout "$current"
    ;;
  toggle|next)
    set_layout "$(next_layout "$current")"
    ;;
  set)
    set_layout "''${2:-}"
    ;;
  master|dwindle|scrolling|monocle)
    set_layout "$arg"
    ;;
  *)
    echo "Usage: $(basename "$0") [toggle|next|init|set <layout>|master|dwindle|scrolling|monocle]" >&2
    exit 1
    ;;
  esac
''
