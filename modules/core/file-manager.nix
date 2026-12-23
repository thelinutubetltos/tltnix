# Installs the file manager picked at install time (see ../file-manager.nix).
# `thunarEnable = true;` in variables.nix also adds Thunar alongside it.
{
  host,
  pkgs,
  lib,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  fm = import ../file-manager.nix vars;
  desktop = vars.desktop or "hyprland";
in {
  assertions = [
    {
      assertion = builtins.elem fm.choice fm.choices;
      message = "variables.nix: fileManager must be one of ${lib.concatStringsSep ", " fm.choices} (it is \"${fm.choice}\").";
    }
  ];

  programs.thunar = {
    # Only ever turn it on: Xfce enables Thunar itself.
    enable = lib.mkIf (fm.name == "thunar" || (vars.thunarEnable or false)) true;
    plugins = [
      pkgs.thunar-archive-plugin
      pkgs.thunar-volman
    ];
  };

  # Plasma, COSMIC and Cinnamon bring Dolphin / Files / Nemo themselves.
  environment.systemPackages =
    [pkgs.ffmpegthumbnailer] # video / image previews
    ++ lib.optional (fm.name == "dolphin" && desktop != "plasma") pkgs.kdePackages.dolphin
    ++ lib.optional (fm.name == "nautilus") pkgs.nautilus
    ++ lib.optional (fm.name == "luciole") pkgs.luciole
    ++ lib.optional (fm.name == "nemo" && desktop != "cinnamon") pkgs.nemo-with-extensions
    ++ lib.optional (fm.name == "cosmic-files" && desktop != "cosmic") pkgs.cosmic-files;
}
