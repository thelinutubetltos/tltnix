# A simple startup menu, like Windows' system restore: the current TLTnix
# plus the two versions before it, named "Roll back 1" and "Roll back 2",
# shown for 10 seconds. (Older versions stay on disk until cleaned up, but
# aren't listed.) Hosts can show more with
# `boot.loader.systemd-boot.configurationLimit`.
{
  lib,
  pkgs,
  ...
}: let
  # Runs after NixOS writes the menu entries: newest = "TLTnix", the next two
  # = "Roll back 1/2" with the date they were made.
  renameEntries = pkgs.writeShellScript "tltnix-boot-names" ''
    set -u
    dir=/boot/loader/entries
    n=0
    for f in $(${pkgs.gnugrep}/bin/grep -l '^version [0-9]*$' "$dir"/nixos-*.conf 2>/dev/null |
               while read -r e; do echo "$(${pkgs.gnused}/bin/sed -n 's/^version //p' "$e") $e"; done |
               ${pkgs.coreutils}/bin/sort -rn | ${pkgs.coreutils}/bin/cut -d' ' -f2-); do
      # When this version was made: the date of its system profile link.
      gen=$(${pkgs.gnused}/bin/sed -n 's/^version //p' "$f")
      when=""
      link=/nix/var/nix/profiles/system-$gen-link
      [ -L "$link" ] && when=" ($(${pkgs.coreutils}/bin/date -d "@$(${pkgs.coreutils}/bin/stat -c %Y "$link")" '+%b %-d, %Y %-I:%M %p'))"
      case $n in
        0) title="TLTnix" ;;
        *) title="Roll back $n: TLTnix$when" ;;
      esac
      ${pkgs.gnused}/bin/sed -i "s|^title .*|title $title|" "$f"
      n=$((n + 1))
    done
  '';
in {
  boot.loader = {
    timeout = lib.mkDefault 10;
    systemd-boot = {
      configurationLimit = lib.mkDefault 3;
      extraInstallCommands = "${renameEntries}";
      # No editing boot options at the menu.
      editor = false;
    };
    grub.configurationLimit = lib.mkDefault 3;
  };
}
