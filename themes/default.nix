# The host's color scheme, shared by Stylix, Plasma and Noctalia.
#   (import ../themes { inherit lib inputs; }) vars  ->  null when the host
#   has no `colorScheme` (it then keeps Stylix's wallpaper colors), else:
#   { id name source file mode; colors = palette for `theme` (dark/light);
#     palette = both; rgb = "#rrggbb" -> "r,g,b"; base16 = Stylix scheme; }
{
  lib,
  inputs,
}: vars: let
  schemes = import ./schemes.nix;
  id = vars.colorScheme or null;
  mode = vars.theme or "dark";
  rgb = hex: let
    h = lib.removePrefix "#" hex;
    byte = i: toString (lib.fromHexString (builtins.substring i 2 h));
  in "${byte 0},${byte 2},${byte 4}";
  strip = lib.removePrefix "#";
  # Blend of two "#rrggbb" colors, `pct` percent of the way from a to b,
  # as "#rrggbb".
  mix = pct: a: b: let
    ch = hex: i: lib.fromHexString (builtins.substring i 2 (strip hex));
    two = n: let
      h = lib.toLower (lib.toHexString n);
    in
      if builtins.stringLength h < 2
      then "0" + h
      else h;
  in
    "#" + lib.concatMapStrings (i: two ((ch a i * (100 - pct) + ch b i * pct) / 100)) [0 2 4];
in
  if id == null
  then null
  else let
    s = schemes.${id};
    file =
      if s.source == "builtin"
      then ./builtin + "/${id}.json"
      else "${inputs.noctalia-palettes}/${s.name}/${s.name}.json";
    palette = builtins.fromJSON (builtins.readFile file);
    c = palette.${mode};
    t = c.terminal;
  in
    assert lib.assertMsg (schemes ? ${id}) "variables.nix: colorScheme \"${id}\" is not one of ${lib.concatStringsSep ", " (builtins.attrNames schemes)}"; {
      inherit id file mode palette rgb mix;
      inherit (s) name source;
      colors = c;
      # Material-style roles for templates (KDE color scheme); the palette has
      # the main ones, the rest are blended from them.
      roles =
        c
        // {
          background = c.surface;
          on_background = c.on_surface;
          surface_variant = c.surface_container;
          surface_container_lowest = mix 40 c.surface "#000000";
          surface_container_low = mix 50 c.surface c.surface_container;
          surface_container_high = mix 50 c.surface_container c.outline_variant;
          primary_container = mix 30 c.surface c.primary;
          on_primary_container = c.on_surface;
          on_secondary_container = mix 60 c.on_surface c.secondary;
          tertiary_container = mix 30 c.surface c.tertiary;
          error_container = mix 30 c.surface c.error;
        };
      # Base16 for Stylix (GTK, Qt, terminals, editors ...).
      base16 = lib.mapAttrs (_: x: lib.toLower (strip x)) {
        base00 = c.surface;
        base01 = c.surface_container;
        base02 = c.outline_variant;
        base03 = mix 50 c.surface c.on_surface; # comments, muted text
        base04 = c.on_surface_variant;
        base05 = c.on_surface;
        base06 = c.on_hover;
        base07 = t.bright.white;
        base08 = t.normal.red;
        base09 = c.tertiary;
        base0A = t.normal.yellow;
        base0B = t.normal.green;
        base0C = t.normal.cyan;
        base0D = t.normal.blue;
        base0E = c.primary;
        base0F = c.error;
      };
    }
