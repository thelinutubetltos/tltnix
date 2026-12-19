# One machine. The tltnix installer copies hosts/_template to
# hosts/<hostname>/, fills in variables.nix and writes hardware.nix.
{...}: {
  imports = [
    ./hardware.nix
    ./host-packages.nix
  ];
}
