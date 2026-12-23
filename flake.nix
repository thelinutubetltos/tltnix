{
  description = "TLTnix";

  inputs = {
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nvf.url = "github:notashelf/nvf";
    stylix.url = "github:danth/stylix/master";
    nix-flatpak.url = "github:gmodena/nix-flatpak?ref=latest";

    # Noctalia's community color palettes (the installer's Color scheme page).
    noctalia-palettes = {
      url = "github:noctalia-dev/community-palettes/e67cef010ca25723e4b810c83aabaa50ade2682d";
      flake = false;
    };

    # Now avilable in nikpkgs
    # Leaving this in case need latest build
    # noctalia = {
    #   url = "github:noctalia-dev/noctalia";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };

    # Luciole, the Noctalia developers' file manager (not in nixpkgs yet).
    # Pinned to a release; built with our nixpkgs through its overlay.
    luciole = {
      url = "github:noctalia-dev/luciole/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Checking nixvim to see if it's better
    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake/beta";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    synfetch = {
      url = "github:SXSLVT/synfetch";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    ghee = {
      # Archive download, not git: rebuilds (updates, theme changes) run as
      # admin without git on PATH, and a git+https input fails there.
      url = "https://codeberg.org/justaguylinux/ghee/archive/39e6070eaa9c1e4594916abc0cd615bdf7e1d608.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    alejandra = {
      url = "github:kamadorueda/alejandra";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    nix-flatpak,
    ...
  } @ inputs: let
    system = "x86_64-linux";
    inherit (nixpkgs) lib;

    # Every folder in hosts/ that has a hardware.nix is one machine. Its
    # variables.nix names the user and the GPU profile. The installer adds a
    # new folder per install; hosts/_template is what it copies.
    hostNames = builtins.attrNames (lib.filterAttrs
      (name: type: type == "directory" && builtins.pathExists (./hosts + "/${name}/hardware.nix"))
      (builtins.readDir ./hosts));

    mkHost = host: let
      vars = import ./hosts/${host}/variables.nix;
      inherit (vars) username profile;
    in
      nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {inherit inputs username host profile;};
        modules = [
          ./modules/core/overlays.nix
          ./profiles/${profile}
          nix-flatpak.nixosModules.nix-flatpak
        ];
      };
    # The distro part of this repo, as shipped on the ISO and copied to
    # ~/tltnix by the installer: no personal hosts (only hosts/_template), no
    # wallpapers outside wallpapers/tltnix, no git metadata.
    tltnixSrc = lib.cleanSourceWith {
      name = "tltnix-src";
      src = self;
      filter = path: type: let
        rel = lib.removePrefix (toString self + "/") (toString path);
        parts = lib.splitString "/" rel;
      in
        !(
          (builtins.head parts == "hosts" && builtins.length parts >= 2 && builtins.elemAt parts 1 != "_template")
          || (builtins.head parts == "wallpapers" && builtins.length parts >= 2 && builtins.elemAt parts 1 != "tltnix")
          || builtins.elem (builtins.head parts) [".git" "result"]
        );
    };
  in {
    # Build with: nixos-rebuild switch --flake ~/tltnix#<hostname>
    nixosConfigurations =
      lib.genAttrs hostNames mkHost
      // {
        # The installer ISO (see iso/default.nix)
        tltnix-iso = nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {inherit tltnixSrc;};
          modules = [
            "${nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-graphical-calamares-plasma6.nix"
            ./iso
          ];
        };
      };

    checks.${system} = {
      qs-qml = import ./tests/qml {
        pkgs = nixpkgs.legacyPackages.${system};
      };
    };

    formatter.x86_64-linux = inputs.alejandra.packages.x86_64-linux.default;
  };
}
