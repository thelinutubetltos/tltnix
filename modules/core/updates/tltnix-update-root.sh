#!/usr/bin/env bash
# Run as root by tltnix-update (through pkexec): switch to the new system, and
# if that fails after the new version was already made current (e.g. a
# service or Home Manager failed during the switch), go back to the version
# that was running before and forget the failed one, so nothing is changed.
set -u
target="${1:?flake#host}"
dir="${TLTNIX_PROFILE_DIR:-/nix/var/nix/profiles}"
profile="$dir/system"
old=$(readlink "$profile")

nixos-rebuild switch --flake "$target" && exit 0
rc=$?

new=$(readlink "$profile")
if [ "$new" != "$old" ]; then
  echo "== Switching back to the version you had before"
  ln -sfn "$old" "$profile"
  rm -f -- "$dir/$new"
  "$profile/bin/switch-to-configuration" switch ||
    echo "(some settings may only be fully restored after a restart)"
fi
exit "$rc"
