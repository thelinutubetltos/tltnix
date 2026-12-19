{pkgs}:
# Log out of Hyprland. 0.57+ only accepts Lua dispatchers ("hyprctl dispatch exit"
# fails), so every logout menu calls this one script instead.
pkgs.writeShellScriptBin "hypr-logout" ''
  exec ${pkgs.hyprland}/bin/hyprctl dispatch 'hl.dsp.exit()'
''
