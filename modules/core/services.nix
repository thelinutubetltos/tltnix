{
  profile,
  host,
  ...
}: let
  # Remote login over SSH is off unless a host turns it on (`sshEnable = true;`
  # in variables.nix): an install shouldn't accept network logins by default.
  sshEnable = (import ../../hosts/${host}/variables.nix).sshEnable or false;
in {
  # Services to start
  services = {
    upower.enable = true; # noctalia shell battery
    libinput.enable = true; # Input Handling
    fstrim.enable = true; # SSD Optimizer
    gvfs.enable = true; # For Mounting USB & More
    power-profiles-daemon.enable = true;
    fwupd.enable = profile != "vm"; # firmware updates (BIOS, docks, drives): fwupdmgr
    hardware.bolt.enable = profile != "vm"; # Thunderbolt devices and docks
    openssh = {
      enable = sshEnable;
      settings = {
        PermitRootLogin = "no"; # Prevent root from SSH login
        PasswordAuthentication = true; #Users can SSH using kb and password
        KbdInteractiveAuthentication = true;
      };
      ports = [22];
    };
    blueman.enable = true; # Bluetooth Support
    tumbler.enable = true; # Image/video preview
    gnome.gnome-keyring.enable = true;

    smartd = {
      enable =
        if profile == "vm"
        then false
        else true;
      autodetect = true;
    };
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      # `jack.enable` is deprecated: it exports pipewire's jack libraries on a
      # global LD_LIBRARY_PATH, which is impure and now emits an eval warning.
      # For JACK clients, run them through the `pw-jack` wrapper instead: add
      # `pkgs.pipewire.jack` to the packages and start the app as
      # `pw-jack <app>`.
      extraConfig.pipewire."92-low-latency" = {
        "context.properties" = {
          "default.clock.rate" = 48000;
          "default.clock.quantum" = 256;
          "default.clock.min-quantum" = 256;
          "default.clock.max-quantum" = 256;
        };
      };
      extraConfig.pipewire-pulse."92-low-latency" = {
        context.modules = [
          {
            name = "libpipewire-module-protocol-pulse";
            args = {
              pulse.min.req = "256/48000";
              pulse.default.req = "256/48000";
              pulse.max.req = "256/48000";
              pulse.min.quantum = "256/48000";
              pulse.max.quantum = "256/48000";
            };
          }
        ];
      };
    };
  };
}
