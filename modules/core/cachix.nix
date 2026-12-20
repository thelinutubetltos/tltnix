# Package sources besides building locally. The TLTnix package repo holds
# the pieces TLTnix adds that none of the others provide (themes, wallpapers,
# its own apps), pre-built and signed, so installs and updates download them.
{lib, ...}: {
  nix.settings = {
    substituters = lib.mkAfter [
      "https://cache.nixos.org"
      "https://hyprland.cachix.org"
      "https://nix-community.cachix.org"
      "https://pub-1ee244f9a1564512b6bc001035b6c1cd.r2.dev/cache"
    ];
    trusted-public-keys = lib.mkAfter [
      "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "tltnix-cache-1:GH4vt38vxpR2aGdo/M59lnOTrfkE2KGepQSNrn9qFL4="
    ];
  };
}
