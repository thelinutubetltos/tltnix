# First login: give new users the TLTnix wallpapers in ~/Pictures/Wallpapers
# (the folder Noctalia's wallpaper picker uses). Only runs when the folder
# does not exist yet, so an existing collection is never touched.
{lib, ...}: {
  home.activation.tltnixWallpapers = lib.hm.dag.entryAfter ["writeBoundary"] ''
    dir="$HOME/Pictures/Wallpapers"
    src=/run/current-system/sw/share/wallpapers/tltnix
    if [ ! -e "$dir" ] && [ -d "$src" ]; then
      run mkdir -p "$dir"
      run cp -L "$src"/*.jpg "$dir"/
      run chmod u+w "$dir"/*.jpg
    fi
  '';
}
