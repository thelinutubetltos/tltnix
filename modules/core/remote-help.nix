# Remote help: lets someone you trust (for example the person who set up this
# PC) connect to it from anywhere to help, through Tailscale: a private,
# encrypted link between your own devices, with nothing opened to the
# internet and no password to guess (it uses your Tailscale account).
#
# Off by default. `tltnix-remote-help on` turns it on (sets
# `remoteHelp = true;` in variables.nix, applies it, opens the Tailscale
# login); `tltnix-remote-help off` turns it off again; `status` shows it.
{
  pkgs,
  lib,
  host,
  username,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  enabled = vars.remoteHelp or false;
  helper = pkgs.writeShellApplication {
    name = "tltnix-remote-help";
    runtimeInputs = with pkgs; [gnused gnugrep coreutils xdg-utils git];
    text = ''
      vars="$HOME/tltnix/hosts/${host}/variables.nix"
      rebuild() {
        echo "== Applying (you'll be asked for your password)"
        # In the same password prompt: apply, then let this user log in to
        # Tailscale (the rebuild doesn't run that step when Tailscale was
        # already running).
        # shellcheck disable=SC2016
        pkexec env PATH="$PATH:/run/current-system/sw/bin" sh -c \
          'nixos-rebuild switch --flake "$1" && { systemctl start tailscaled-set.service 2>/dev/null || true; }' \
          sh "$HOME/tltnix#${host}"
      }
      set_var() {
        if grep -q '^  remoteHelp = ' "$vars"; then
          sed -i "s/^  remoteHelp = .*/  remoteHelp = $1;/" "$vars"
        else
          sed -i "0,/^{/s//{\n  # Let a trusted helper connect through Tailscale (tltnix-remote-help).\n  remoteHelp = $1;/" "$vars"
        fi
      }
      case "''${1:-status}" in
        on)
          if ! command -v tailscale >/dev/null || ! systemctl is-active -q tailscaled; then
            set_var true
            rebuild
            # Wait for Tailscale to start (and allow this user to log in).
            for _ in $(seq 1 30); do
              systemctl is-active -q tailscaled && break
              sleep 1
            done
            sleep 3
          fi
          echo "== Log in to Tailscale in the browser window that opens."
          echo "   Use the SAME account as the person who will help you."
          /run/current-system/sw/bin/tailscale up --ssh --timeout 10m --qr=false 2>&1 |
            while read -r line; do
              echo "$line"
              url=$(echo "$line" | grep -o 'https://login.tailscale.com/[^ ]*' || true)
              [ -n "$url" ] && xdg-open "$url" >/dev/null 2>&1 &
            done
          /run/current-system/sw/bin/tailscale status --self=true --peers=false 2>/dev/null &&
            echo "== Remote help is on. This PC is: $(/run/current-system/sw/bin/tailscale ip -4 2>/dev/null | head -1)"
          ;;
        off)
          /run/current-system/sw/bin/tailscale logout 2>/dev/null || true
          set_var false
          rebuild
          echo "== Remote help is off."
          ;;
        status)
          if command -v tailscale >/dev/null && systemctl is-active -q tailscaled; then
            tailscale status
          else
            echo "Remote help is off. Turn it on with: tltnix-remote-help on"
          fi
          ;;
        *) echo "usage: tltnix-remote-help on | off | status"; exit 64 ;;
      esac
    '';
  };
in {
  environment.systemPackages = [helper];
  services.tailscale = lib.mkIf enabled {
    enable = true;
    # The user can log in/out without sudo; helpers connect with Tailscale SSH
    # (no OpenSSH server, no passwords).
    extraSetFlags = ["--operator=${username}" "--ssh"];
  };
}
