# Fingerprint unlock (`fingerprint = true;` in variables.nix; the installer
# sets it when it finds a supported reader).
#
# - Lock screen (Plasma): password box and finger reader work at the same
#   time (Plasma's own kde-fingerprint setup).
# - Login screen and sudo: type the password as usual, OR press Enter with
#   the password empty and then swipe. (NixOS normally asks for the finger
#   first, which makes a typed password wait until the reader gives up; here
#   the password is checked first.)
# - Password windows (updates, TLTnix Theme): Plasma's window won't send an
#   empty password, so there the finger comes first: swipe right away, or
#   the password box takes over after 10 seconds or 3 failed swipes.
# - Record a finger: System Settings > Users > Configure Fingerprint
#   Authentication (Plasma), or `fprintd-enroll` in a terminal.
{
  config,
  lib,
  host,
  ...
}: let
  vars = import ../../hosts/${host}/variables.nix;
  enabled = vars.fingerprint or false;
  pam = config.security.pam.services;
  passwordFirst = name: {
    ${name}.rules.auth.fprintd.order = pam.${name}.rules.auth.unix.order + 10;
  };
in
  lib.mkIf enabled {
    services.fprintd.enable = true;
    security.pam.services = lib.mkMerge ((map passwordFirst ["login" "sudo"])
      ++ [
        # The login screen runs the "login" rules (password, then finger);
        # its own extra finger step would come before the password.
        {sddm.fprintAuth = false;}
        # Finger first (default order), but give up quickly.
        {"polkit-1".rules.auth.fprintd.args = ["timeout=10" "max-tries=3"];}
      ]);
  }
