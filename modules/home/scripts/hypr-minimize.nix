# Minimize windows to a hidden workspace and pick them back from a carousel.
# Super+Shift+Space minimizes, Super+Space opens the carousel (see binds.nix).
{pkgs}:
pkgs.writeShellScriptBin "hypr-minimize" ''
  export PATH=${pkgs.lib.makeBinPath [pkgs.grim pkgs.libnotify]}:$PATH
  export HYPR_MINIMIZE_QML=${./minimize/carousel.qml}
  exec ${pkgs.python3}/bin/python3 ${./minimize/hypr-minimize.py} "$@"
''
