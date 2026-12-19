# `rebuild` = apply ~/tltnix for this computer. Extra args pass through
# (e.g. `rebuild boot` instead of switch, or `rebuild switch --show-trace`).
{
  pkgs,
  username,
  host,
  ...
}: {
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "rebuild" ''
      action="''${1:-switch}"
      [ $# -gt 0 ] && shift
      exec sudo /run/current-system/sw/bin/nixos-rebuild "$action" --flake /home/${username}/tltnix#${host} "$@"
    '')
  ];
}
