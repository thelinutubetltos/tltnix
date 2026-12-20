# COSMIC: first login only, start with the installer's color scheme and
# Dark/Light mode. These are COSMIC's own theme settings (the same ones
# Settings > Desktop > Appearance writes), so users can change them there.
{
  lib,
  host,
  inputs,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  scheme = (import ../../themes {inherit lib inputs;}) vars;
  mode = vars.theme or "dark";
  builder = "com.system76.CosmicTheme.${
    if mode == "dark"
    then "Dark"
    else "Light"
  }.Builder/v1";

  # "#rrggbb" -> RON color with 0..1 channels.
  chan = hex: i: let
    v = lib.fromHexString (builtins.substring i 2 (lib.removePrefix "#" hex));
  in
    toString (v / 255.0);
  srgb = hex: "(red: ${chan hex 0}, green: ${chan hex 2}, blue: ${chan hex 4})";
  srgba = hex: "(red: ${chan hex 0}, green: ${chan hex 2}, blue: ${chan hex 4}, alpha: 1.0)";

  # "${wallpaper}" puts the image itself in the system (toString only gave
  # the path inside the TLTnix source, which a fresh install doesn't have:
  # COSMIC then showed no wallpaper).
  wallpaper = "${vars.stylixImage}";
  background = ''
    (
        output: "all",
        source: Path("${wallpaper}"),
        filter_by_theme: false,
        rotation_frequency: 300,
        filter_method: Lanczos,
        scaling_mode: Zoom,
        sampling_method: Alphanumeric,
    )
  '';

  files =
    {
      "com.system76.CosmicTheme.Mode/v1/is_dark" = lib.boolToString (mode == "dark");
      "com.system76.CosmicTheme.Mode/v1/auto_switch" = "false";
      # Papirus, the TLTnix icon set.
      "com.system76.CosmicTk/v1/icon_theme" = "\"${
        if mode == "dark"
        then "Papirus-Dark"
        else "Papirus-Light"
      }\"";
      # The TLTnix wallpaper on every screen.
      "com.system76.CosmicBackground/v1/same-on-all" = "true";
      "com.system76.CosmicBackground/v1/all" = background;
    }
    // lib.optionalAttrs (scheme != null) (let
      c = scheme.colors;
    in {
      "${builder}/accent" = "Some(${srgb c.primary})";
      "${builder}/bg_color" = "Some(${srgba c.surface})";
      "${builder}/primary_container_bg" = "Some(${srgba c.surface_container})";
      "${builder}/text_tint" = "Some(${srgb c.on_surface})";
      "${builder}/neutral_tint" = "Some(${srgb c.on_surface_variant})";
      "${builder}/destructive" = "Some(${srgb c.error})";
    });
in {
  home.activation.tltnixCosmicTheme = lib.hm.dag.entryAfter ["writeBoundary"] ''
    cfg="''${XDG_CONFIG_HOME:-$HOME/.config}/cosmic"
    if [ ! -e "$cfg/com.system76.CosmicTheme.Mode" ]; then
      ${lib.concatStrings (lib.mapAttrsToList (path: value: ''
        run mkdir -p "$cfg/${dirOf path}"
        printf '%s' ${lib.escapeShellArg value} > "$cfg/${path}"
      '')
      files)}
    fi
    # Repair installs from before 1.0.19: if the wallpaper setting points at
    # a file that doesn't exist, use the TLTnix wallpaper. (A wallpaper the
    # user picked is left alone.)
    bg="$cfg/com.system76.CosmicBackground/v1/all"
    if [ -e "$bg" ]; then
      cur=$(sed -n 's/.*Path("\(.*\)").*/\1/p' "$bg" | head -1)
      if [ -n "$cur" ] && [ ! -e "$cur" ]; then
        printf '%s' ${lib.escapeShellArg background} > "$bg"
      fi
    fi
  '';
}
