# Your own extra packages and settings for this machine.
# Find packages at https://search.nixos.org, add them below, then run `rebuild`.
{pkgs, ...}: {
  environment.systemPackages = with pkgs; [
    # e.g. gimp vlc
  ];
}
