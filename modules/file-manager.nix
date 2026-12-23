# The file manager picked at install time: `fileManager = "<name>";` in the
# host's variables.nix. "default" means the desktop's own: Dolphin on Plasma,
# Files on COSMIC, Nemo on Cinnamon, Thunar on the others. Luciole is the
# Noctalia developers' file manager (offered on the Noctalia desktops). Shared by
# modules/core/file-manager.nix, the home default apps and Hyprland binds.
vars: let
  desktop = vars.desktop or "hyprland";
  choice = vars.fileManager or "default";
  name =
    if choice == "default"
    then
      {
        hyprland = "thunar";
        niri = "thunar";
        sway = "thunar";
        plasma = "dolphin";
        cosmic = "cosmic-files";
        xfce = "thunar";
        cinnamon = "nemo";
      }.${
        desktop
      } or "thunar"
    else choice;
  info =
    {
      thunar = {
        command = "thunar";
        desktopId = "thunar.desktop";
      };
      dolphin = {
        command = "dolphin";
        desktopId = "org.kde.dolphin.desktop";
      };
      nautilus = {
        command = "nautilus --new-window";
        desktopId = "org.gnome.Nautilus.desktop";
      };
      nemo = {
        command = "nemo";
        desktopId = "nemo.desktop";
      };
      luciole = {
        command = "luciole";
        desktopId = "dev.noctalia.luciole.desktop";
      };
      cosmic-files = {
        command = "cosmic-files";
        desktopId = "com.system76.CosmicFiles.desktop";
      };
    }.${
      name
    };
in
  info
  // {
    inherit choice name;
    choices = ["default" "thunar" "dolphin" "nautilus" "nemo" "luciole"];
  }
