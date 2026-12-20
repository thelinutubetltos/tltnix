#!/usr/bin/env bash
# tltnix-update check [--notify] | apply
# Updates ~/tltnix from the public TLTnix release while keeping this computer's
# own folder (hosts/<name>) untouched, then rebuilds the system.
set -uo pipefail
FLAKE="${TLTNIX_FLAKE:-$HOME/tltnix}"
HOST="${TLTNIX_HOST:?}"
BRANCH="${TLTNIX_BRANCH:-release}"
git() { command git -C "$FLAKE" "$@"; }

fetch() {
  git remote get-url upstream >/dev/null 2>&1 || git remote add upstream "${TLTNIX_REPO:?}"
  git fetch -q upstream "$BRANCH" 2>/dev/null
}
# Everything except this computer's own folder.
differs() { ! git diff --quiet "upstream/$BRANCH" HEAD -- . ":(exclude)hosts/$HOST"; }

case "${1:-check}" in
check)
  fetch || { echo "offline"; exit 2; }
  if differs; then
    echo "update-available"
    if [ "${2:-}" = "--notify" ]; then
      # --expire-time 0: stays on screen until clicked or closed (no timeout).
      action=$(notify-send --app-name "TLTnix" --icon tltnix --expire-time 0 --wait \
        --action "open=Update" "Updates available" \
        "A TLTnix update with new features or security fixes is ready. Click Update to install it." 2>/dev/null)
      [ "$action" = "open" ] && exec tltnix-updater
    fi
    exit 0
  fi
  echo "up-to-date"; exit 1 ;;
version)
  tr -d '"[:space:]' < "$FLAKE/version.nix"; echo ;;
remote-version)
  git show "upstream/$BRANCH:version.nix" 2>/dev/null | tr -d '"[:space:]'; echo ;;
notes)
  git log --format='• %s (%cs)' -n 15 "upstream/$BRANCH" ;;
apply)
  fetch || { echo "Could not reach the TLTnix update server. Check your internet connection."; exit 2; }
  if ! differs; then echo "Already up to date."; exit 0; fi
  if ! git diff --quiet HEAD -- . ":(exclude)hosts/$HOST" || [ -n "$(git ls-files --others --exclude-standard -- . ":(exclude)hosts/$HOST")" ]; then
    echo "Note: changes you made outside hosts/$HOST will be replaced by the update."
  fi
  before=$(git rev-parse HEAD)
  echo "== Updating TLTnix files"
  # Remove files the release no longer has (except this computer's folder),
  # then take every file from the release.
  comm -23 <(git ls-files | grep -v "^hosts/$HOST/" | sort) \
           <(git ls-tree -r --name-only "upstream/$BRANCH" | sort) |
    while read -r f; do git rm -q --cached -- "$f" && rm -f -- "$FLAKE/$f"; done
  find "$FLAKE" -mindepth 1 -type d -empty -not -path "$FLAKE/.git/*" -not -path "$FLAKE/hosts/$HOST*" -delete
  git checkout "upstream/$BRANCH" -- .
  git add -A
  git -c user.name="TLTnix updater" -c user.email=updater@tltnix.invalid \
    commit -q -m "TLTnix update ($(git rev-parse --short "upstream/$BRANCH"))" || true
  echo "== Rebuilding the system (this can take a while)"
  # pkexec clears the environment; pass PATH on so nix finds git and friends.
  # The root helper also undoes a switch that failed halfway.
  if pkexec env PATH="$PATH" "${TLTNIX_ROOT_HELPER:?}" "$FLAKE#$HOST"; then
    restart=no
    for part in kernel kernel-modules etc/modprobe.d/nixos.conf; do
      [ "$(readlink -f /run/booted-system/$part)" = "$(readlink -f /run/current-system/$part)" ] || restart=yes
    done
    if [ "$restart" = yes ]; then echo "== Done. Restart the computer to finish the update."
    else echo "== Done. Everything is ready to use."; fi
  else
    echo "== The update failed; putting everything back as it was."
    git reset -q --hard "$before"
    exit 1
  fi ;;
*) echo "usage: tltnix-update check [--notify] | notes | apply"; exit 64 ;;
esac
