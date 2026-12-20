{
  config,
  host,
  inputs,
  pkgs,
  username,
  profile,
  ...
}: let
  hostVars = import ../../hosts/${host}/variables.nix;
  # The host's settings, with "default" terminal/editor resolved (apps.nix).
  tltnix = let apps = import ../apps.nix hostVars; in hostVars // {inherit (apps) terminal editor;};
  inherit (tltnix) gitUsername;
in {
  programs.zsh.enable = true;
  imports = [inputs.home-manager.nixosModules.home-manager];
  home-manager = {
    useUserPackages = true;
    # Use the system's pkgs instance so nixpkgs.overlays from
    # modules/core/overlays.nix are visible to Home Manager too.
    useGlobalPkgs = true;
    backupFileExtension = "backup";
    # When a settings file Home Manager manages was replaced again (e.g. by
    # changing a setting in Plasma), replace the old .backup instead of
    # failing the update.
    overwriteBackup = true;
    extraSpecialArgs = {
      inherit inputs username host profile pkgs tltnix;
    };
    users.${username} = {
      imports = [./../home];
      home = {
        username = "${username}";
        homeDirectory = "/home/${username}";
        stateVersion = "23.11";
      };
    };
  };
  # Home Manager sets up the user at boot, before any login session. Keep its
  # tools (gsettings, xfconf, ...) off gvfs: otherwise GIO starts gvfsd-fuse
  # on a throwaway D-Bus connection, it crashes, and leaves a dead FUSE mount
  # at ~/.gvfs that stops file managers from opening the home folder.
  systemd.services."home-manager-${username}".environment = {
    GIO_USE_VFS = "local";
    GVFS_DISABLE_FUSE = "1";
  };
  users.mutableUsers = true;
  users.users.${username} = {
    isNormalUser = true;
    description = "${gitUsername}";
    extraGroups = [
      "adbusers"
      "docker" #access to docker as non-root
      "libvirtd" #Virt manager/QEMU access
      "lp"
      "networkmanager"
      "scanner"
      "wheel" #sudo access
      "vboxusers" #Virtual Box
    ];
    shell = pkgs.zsh;
    ignoreShellProgramCheck = true;
  };
  nix.settings.allowed-users = ["${username}"];
}
