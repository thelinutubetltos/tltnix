#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import configparser
import json
import libcalamares
import glob
import os
import subprocess
import re

import gettext

_ = gettext.translation(
    "calamares-python",
    localedir=libcalamares.utils.gettext_path(),
    languages=libcalamares.utils.gettext_languages(),
    fallback=True,
).gettext


def env_is_set(name):
    envValue = os.environ.get(name)
    return not (envValue is None or envValue == "")

def generateProxyStrings():
    proxyEnv = []
    if env_is_set('http_proxy'):
        proxyEnv.append('http_proxy={}'.format(os.environ.get('http_proxy')))
    if env_is_set('https_proxy'):
        proxyEnv.append('https_proxy={}'.format(os.environ.get('https_proxy')))
    if env_is_set('HTTP_PROXY'):
        proxyEnv.append('HTTP_PROXY={}'.format(os.environ.get('HTTP_PROXY')))
    if env_is_set('HTTPS_PROXY'):
        proxyEnv.append('HTTPS_PROXY={}'.format(os.environ.get('HTTPS_PROXY')))

    if len(proxyEnv) > 0:
        proxyEnv.insert(0, "env")

    return proxyEnv

def pretty_name():
    return _("Installing TLTnix.")


status = pretty_name()


def pretty_status_message():
    return status


def catenate(d, key, *values):
    """
    Sets @p d[key] to the string-concatenation of @p values
    if none of the values are None.
    This can be used to set keys conditionally based on
    the values being found.
    """
    if [v for v in values if v is None]:
        return

    d[key] = "".join(values)


def fix_btrfs_subvolumes(hardware_config, partitions):
    """
    Fix btrfs subvolume configuration in hardware-configuration.nix.

    nixos-generate-config generates incorrect subvol options for btrfs
    by setting them to mount points instead of actual subvolume names.
    This function corrects the subvol options to match what Calamares configured.
    """
    # Map of mount points to their correct btrfs subvolume names
    # These match what is configured in mount.conf btrfsSubvolumes
    # Root uses top-level (no subvolume) for GRUB compatibility
    subvol_map = {
        "/home": "home",
        "/nix": "nix",
    }

    # Check if root is actually btrfs
    root_is_btrfs = False
    for part in partitions:
        if part.get("mountPoint") == "/" and part.get("fs") == "btrfs":
            root_is_btrfs = True
            break

    if not root_is_btrfs:
        return hardware_config

    libcalamares.utils.debug("Fixing btrfs subvolume configuration")

    # Fix subvol options for each mount point
    # nixos-generate-config may generate "subvol=/" instead of "subvol=@"
    for mount_point, correct_subvol in subvol_map.items():
        # Match any "subvol=<something>" and replace with correct subvolume
        # This handles cases like "subvol=/" or "subvol=/home"
        pattern = r'(fileSystems\."{}"[^;]*"subvol=)[^"]*"'.format(re.escape(mount_point))
        replacement = r'\g<1>{}"'.format(correct_subvol)
        hardware_config = re.sub(pattern, replacement, hardware_config, flags=re.DOTALL)

    return hardware_config


# nix internal-json activity/result types
_ACT_COPY_PATH = 100
_ACT_COPY_PATHS = 103
_ACT_BUILDS = 104
_RES_PROGRESS = 105


class NixProgress:
    """Parse nix internal-json output and track build/copy progress."""

    def __init__(self):
        self._builds_done = 0
        self._builds_expected = 0
        self._copies_done = 0
        self._copies_expected = 0
        self._per_act_progress = {}
        self._copy_bytes = {}
        self._activities = {}
        self.fraction = 0.0
        self._floor = 0.0
        self._floor_done = 0
        self.log_messages = []

    def handle(self, line):
        """Process one line. Returns True for @nix lines, False for plain text."""
        line = line.strip()
        if not line:
            return True
        if not line.startswith("@nix "):
            return False
        try:
            msg = json.loads(line[5:])
        except (json.JSONDecodeError, ValueError):
            return False

        action = msg.get("action")
        if action == "start":
            self._on_start(msg)
        elif action == "stop":
            self._on_stop(msg)
        elif action == "result":
            self._on_result(msg)
        elif action == "msg":
            level = msg.get("level", 0)
            text = msg.get("msg", "")
            if level <= 1 and text:
                self.log_messages.append(text)

        self._update()
        return True

    def _on_start(self, msg):
        act_id = msg["id"]
        act_type = msg.get("type", 0)
        self._activities[act_id] = act_type
        text = msg.get("text", "")
        if text and msg.get("level", 5) <= 3:
            self.log_messages.append(text)

    def _on_stop(self, msg):
        act_id = msg["id"]
        self._activities.pop(act_id, None)
        self._copy_bytes.pop(act_id, None)

    def _on_result(self, msg):
        act_id = msg["id"]
        res_type = msg.get("type", 0)
        fields = msg.get("fields", [])
        act_type = self._activities.get(act_id, 0)

        if res_type != _RES_PROGRESS or len(fields) < 2:
            return
        if act_type == _ACT_BUILDS:
            self._per_act_progress[(act_type, act_id)] = (
                "builds",
                fields[0],
                fields[1],
            )
            self._recompute_counts()
        elif act_type == _ACT_COPY_PATHS:
            self._per_act_progress[(act_type, act_id)] = (
                "copies",
                fields[0],
                fields[1],
            )
            self._recompute_counts()
        elif act_type == _ACT_COPY_PATH:
            self._copy_bytes[act_id] = (fields[0], max(fields[1], 1))

    def _update(self):
        count_total = self._builds_expected + self._copies_expected
        count_done = self._builds_done + self._copies_done
        if count_total <= 0:
            return

        # Prevents the channel copy (1 path) from dominating the
        # entire progress bar before the main build starts.
        effective_total = max(count_total, 3)
        count_frac = count_done / effective_total

        # large single-path copies move the bar.
        total_bytes = sum(t for _, t in self._copy_bytes.values())
        done_bytes = sum(d for d, _ in self._copy_bytes.values())
        if total_bytes > 0:
            byte_sub = done_bytes / total_bytes
            step = len(self._copy_bytes) / effective_total
            raw = count_frac + byte_sub * step
        else:
            raw = count_frac
        raw = max(0.0, min(1.0, raw))

        # When the denominator grows (e.g. main build discovers hundreds
        # of new paths), remap remaining work into remaining bar space.
        if raw >= self._floor:
            self._floor = raw
            self._floor_done = count_done
        else:
            new_items = count_done - self._floor_done
            remaining = effective_total - self._floor_done
            if remaining > 0 and new_items >= 0:
                raw = self._floor + (new_items / remaining) * (1.0 - self._floor)
            else:
                raw = self._floor
            raw = max(0.0, min(1.0, raw))
            if raw > self._floor:
                self._floor = raw
                self._floor_done = count_done

        self.fraction = raw

    def _recompute_counts(self):
        bd = be = cd = ce = 0
        for kind, done, expected in self._per_act_progress.values():
            if kind == "builds":
                bd += done
                be += expected
            else:
                cd += done
                ce += expected
        self._builds_done = bd
        self._builds_expected = be
        self._copies_done = cd
        self._copies_expected = ce



# ---------------------------------------------------------------------------
# TLTnix install job
#
# Instead of writing a generic /etc/nixos/configuration.nix, this copies the
# TLTnix flake (shipped on the ISO at /etc/tltnix-src) to ~/tltnix on the new
# system, creates hosts/<hostname>/ from hosts/_template with the choices made
# in the installer, and runs `nixos-install --flake ~/tltnix#<hostname>`.
# The Calamares `users` job that runs after this sets the passwords.
# ---------------------------------------------------------------------------

TLTNIX_SRC = "/etc/tltnix-src"
PUBLIC_REPO = "https://github.com/thelinutubetltos/tltnix.git"

# Every color scheme id in themes/schemes.nix (pc-colorscheme.conf lists them).
COLOR_SCHEMES = [
    "adw",
    "adw-green",
    "alpenglow",
    "atuel",
    "aura",
    "ayu",
    "ayu-blue",
    "ayu-green",
    "ayu-red",
    "birds-of-paradise",
    "breeze",
    "catppuccin",
    "catppuccin-frappe-blue",
    "catppuccin-frappe-green",
    "catppuccin-frappe-lavender",
    "catppuccin-frappe-mauve",
    "catppuccin-frappe-peach",
    "catppuccin-frappe-pink",
    "catppuccin-frappe-rosewater",
    "catppuccin-frappe-sapphire",
    "catppuccin-macchiato-blue",
    "catppuccin-macchiato-green",
    "catppuccin-macchiato-lavender",
    "catppuccin-macchiato-mauve",
    "catppuccin-macchiato-peach",
    "catppuccin-macchiato-pink",
    "catppuccin-macchiato-rosewater",
    "catppuccin-macchiato-sapphire",
    "catppuccin-mocha-blue",
    "catppuccin-mocha-green",
    "catppuccin-mocha-lavender",
    "catppuccin-mocha-maroon",
    "catppuccin-mocha-mauve-lavender",
    "catppuccin-mocha-peach",
    "catppuccin-mocha-pink",
    "catppuccin-mocha-rosewater",
    "catppuccin-mocha-sapphire",
    "cattppuccin-abyssal",
    "cherry-blossom",
    "chocolatada",
    "coral-and-sea",
    "cream",
    "cream-autumn",
    "cream-espresso",
    "creamy-forest",
    "cyberpunk",
    "doomed",
    "dracula",
    "eldritch",
    "everdeer",
    "everforest",
    "everforest-alt",
    "everforest-material",
    "fen",
    "flexoki",
    "frutilla",
    "garnet",
    "github-dark",
    "gnome",
    "gruber-darker",
    "gruvbox",
    "gruvbox-hard",
    "gruvbox-material",
    "gruvbox-material-hard",
    "gruvbox-material-medium",
    "gruvboxalt",
    "heartbox",
    "hexa34c",
    "horizon",
    "inabakumori",
    "jiva",
    "jiva-lotus",
    "jiva-paper",
    "kanagawa",
    "kanagawa-dragon",
    "kanagawa-kasumi",
    "kanagawa-paper",
    "kemuri",
    "kemuri-koke",
    "kemuri-susu",
    "kitten",
    "koneko",
    "lilac-amoled",
    "loam-hard",
    "loam-hard-forest",
    "macaron",
    "matecito",
    "miasma",
    "mine",
    "mizuki-akiyama",
    "monet",
    "monochrome",
    "murasaki",
    "murata",
    "naysayer",
    "neon-surf",
    "noctalia",
    "noctalia-classic",
    "noctalia-legacy",
    "nord",
    "nord-aurora",
    "norman",
    "norman-muted",
    "oasis-abyss",
    "occult-umbral",
    "one",
    "one-dark-two",
    "one-dark-warmer",
    "osaka-jade",
    "oxide",
    "oxocarbon",
    "paradise",
    "peche",
    "rose-pine-alt",
    "rose-pine-moon",
    "rose-pine-moon-alt",
    "rosey-amoled",
    "rose-pine",
    "seabed",
    "seoul256",
    "seoul256-hard",
    "seoul256-soft",
    "shien",
    "shinonome",
    "solarized",
    "solarized-osaka",
    "spiderman",
    "sway-classic",
    "tokyo-night-moon",
    "tokyo-night-storm",
    "tokyo-night",
    "tomorrow",
    "vesper",
    "weebpunk",
    "zenbones",
]

CHOICES = {
    # globalstorage key            -> (allowed values, default)
    "packagechooser_desktop": (["hyprland", "niri", "sway", "plasma", "cosmic", "xfce", "cinnamon"], "hyprland"),
    "packagechooser_theme": (["dark", "light"], "dark"),
    "packagechooser_terminal": (["default", "kitty", "ghostty", "alacritty", "wezterm", "konsole"], "default"),
    "packagechooser_editor": (["default", "kate", "vscode", "neovim"], "default"),
    "packagechooser_browser": (["firefox", "vivaldi", "brave", "google-chrome", "chromium", "zen"], "firefox"),
    "packagechooser_colorscheme": (COLOR_SCHEMES, "catppuccin-macchiato-mauve"),
    "packagechooser_filemanager": (["default", "thunar", "dolphin", "nautilus", "nemo", "luciole"], "default"),
    "packagechooser_gpu": (["auto", "amd", "nvidia", "nvidia-laptop", "amd-nvidia-hybrid", "intel", "vm"], "auto"),
    "packagechooser_ai": (["none", "localai", "localai-images"], "none"),
}


def choice(gs, key):
    allowed, default = CHOICES[key]
    value = gs.value(key)
    if isinstance(value, list):
        value = value[0] if value else None
    if value not in allowed:
        libcalamares.utils.warning("{}: {!r} not one of {}, using {}".format(key, value, allowed, default))
        return default
    return value


def nix_str(value):
    """Escape a Python string for use inside a Nix double-quoted string."""
    return (value or "").replace("\\", "\\\\").replace('"', '\\"').replace("${", "\\${")


def pci_id(slot):
    """'0000:01:00.0' -> 'PCI:1:0:0' (the bus ID format NixOS PRIME wants)."""
    m = re.match(r"(?:[0-9a-fA-F]+:)?([0-9a-fA-F]+):([0-9a-fA-F]+)\.([0-7])", slot)
    if not m:
        return None
    return "PCI:{}:{}:{}".format(int(m.group(1), 16), int(m.group(2), 16), int(m.group(3)))


def detect_gpu():
    """Return (profile, {intelID, amdgpuID, nvidiaID}, rocm_override_or_None)."""
    ids = {}
    try:
        virt = subprocess.run(["systemd-detect-virt"], capture_output=True, text=True).stdout.strip()
    except Exception:
        virt = "none"
    try:
        lspci = subprocess.check_output(["lspci", "-D", "-nn"], text=True)
    except Exception:
        lspci = ""
    gpus = []
    for line in lspci.splitlines():
        if re.search(r"\[(0300|0302|0380)\]", line):
            gpus.append(line)
    vendors = set()
    amd_names = []
    for line in gpus:
        slot = line.split()[0]
        if "[10de:" in line:
            # Fermi/Kepler and older (device ids below 0x1340, e.g. the NVS 5400M
            # in a ThinkPad T530) have no driver in current NVIDIA releases;
            # leave them to the open-source driver and use the other GPU.
            m = re.search(r"\[10de:([0-9a-f]{4})\]", line)
            if m and int(m.group(1), 16) < 0x1340:
                libcalamares.utils.debug("GPU detect: ignoring legacy NVIDIA GPU " + line)
                continue
            vendors.add("nvidia"); ids["nvidiaID"] = pci_id(slot)
        elif "[1002:" in line:
            vendors.add("amd"); ids["amdgpuID"] = pci_id(slot); amd_names.append(line)
        elif "[8086:" in line:
            vendors.add("intel"); ids["intelID"] = pci_id(slot)

    if virt not in ("", "none"):
        profile = "vm"
    elif "nvidia" in vendors and "intel" in vendors:
        profile = "nvidia-laptop"
    elif "nvidia" in vendors and "amd" in vendors:
        profile = "amd-nvidia-hybrid"
    elif "nvidia" in vendors:
        profile = "nvidia"
    elif "amd" in vendors:
        profile = "amd"
    elif "intel" in vendors:
        profile = "intel"
    else:
        profile = "vm"

    # Consumer AMD cards ROCm does not list need an override for local AI.
    rocm = None
    names = " ".join(amd_names)
    if re.search(r"Navi 2[234]", names):
        rocm = "10.3.0"
    elif re.search(r"Navi 3[23]", names):
        rocm = "11.0.0"
    libcalamares.utils.debug("GPU detect: virt={} vendors={} -> {} ids={} rocm={}".format(virt, vendors, profile, ids, rocm))
    return profile, ids, rocm


FPRINT_HWDB = "/etc/tltnix-libfprint.hwdb"


def detect_fingerprint():
    """True when a fingerprint reader that Linux supports is plugged in.
    libfprint's hwdb lists supported USB ids first, then known unsupported
    ones; only the first part counts."""
    supported = set()
    try:
        with open(FPRINT_HWDB) as f:
            for line in f:
                if line.startswith("# Known unsupported"):
                    break
                m = re.match(r"usb:v([0-9A-Fa-f]{4})p([0-9A-Fa-f]{4})", line)
                if m:
                    supported.add((m.group(1).lower(), m.group(2).lower()))
    except OSError:
        return False
    for dev in glob.glob("/sys/bus/usb/devices/*"):
        try:
            with open(os.path.join(dev, "idVendor")) as v, open(os.path.join(dev, "idProduct")) as p:
                if (v.read().strip().lower(), p.read().strip().lower()) in supported:
                    return True
        except OSError:
            continue
    return False


def console_keymap(gs):
    if gs.value("keyboardVConsoleKeymap"):
        return gs.value("keyboardVConsoleKeymap").strip()
    layout = gs.value("keyboardLayout") or "us"
    variant = gs.value("keyboardVariant") or "-"
    try:
        rows = [l.split() for l in open("/run/current-system/sw/share/systemd/kbd-model-map") if l.strip() and not l.startswith("#")]
        same = [r for r in rows if len(r) > 3 and r[1] == layout]
        for r in same:
            if variant in r[3]:
                return r[0]
        if same:
            return same[0][0]
    except OSError:
        pass
    return "us"


def sh(cmd, stdin=""):
    """Run a command as root in the live system; raise on failure.

    host_env_process_output takes (command, callback, input str, timeout)
    and returns the exit code; it does not raise by itself.
    """
    libcalamares.utils.debug("run: {}".format(" ".join(cmd)))
    rc = libcalamares.utils.host_env_process_output(cmd, None, stdin or "")
    if rc != 0:
        raise subprocess.CalledProcessError(rc, cmd)
    return rc


def write_file(path, text):
    sh(["cp", "/dev/stdin", path], text)


def run():
    """Install TLTnix."""

    INSTALL_PROGRESS_START = 0.15
    INSTALL_PROGRESS_END = 1.0

    global status
    status = _("Preparing TLTnix")
    libcalamares.job.setprogress(0.01)

    gs = libcalamares.globalstorage
    root = gs.value("rootMountPoint")
    fw_type = gs.value("firmwareType")
    bootdev = "nodev" if gs.value("bootLoader") is None else gs.value("bootLoader")["installPath"]
    partitions = gs.value("partitions") or []

    username = gs.value("username")
    if not username:
        return (_("No user"), _("The installer did not get a username."))
    fullname = gs.value("fullname") or username
    hostname = gs.value("hostname") or "tltnix"
    if hostname.startswith("_") or not re.match(r"^[A-Za-z0-9][A-Za-z0-9-]*$", hostname):
        return (_("Invalid computer name"), _("Use letters, numbers and dashes only."))

    # ---- machine-specific boot/encryption settings -> hosts/<host>/installer.nix
    inst = []
    root_is_btrfs = any(p.get("mountPoint") == "/" and p.get("fs") == "btrfs" for p in partitions)
    if fw_type == "efi":
        inst.append("  # UEFI: systemd-boot (the TLTnix default)")
    elif bootdev != "nodev":
        inst.append("  # BIOS: GRUB instead of systemd-boot")
        inst.append("  boot.loader.systemd-boot.enable = lib.mkForce false;")
        inst.append("  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;")
        inst.append("  boot.loader.grub.enable = true;")
        inst.append('  boot.loader.grub.device = "{}";'.format(bootdev))
        inst.append("  boot.loader.grub.useOSProber = true;")
        if root_is_btrfs:
            inst.append('  boot.loader.grub.fsIdentifier = "provided";')
    else:
        inst.append("  boot.loader.systemd-boot.enable = lib.mkForce false;")
        inst.append("  boot.loader.grub.enable = false;")

    for part in partitions:
        if part.get("claimed") is True and part.get("fsName") in ("luks", "luks2") and part.get("device") and part.get("fs") == "linuxswap":
            inst.append('  boot.initrd.luks.devices."{}".device = "/dev/disk/by-uuid/{}";'.format(part["luksMapperName"], part["uuid"]))

    root_is_encrypted = boot_is_encrypted = boot_is_partition = False
    for part in partitions:
        if part.get("mountPoint") == "/":
            root_is_encrypted = part.get("fsName") in ("luks", "luks2")
        elif part.get("mountPoint") == "/boot":
            boot_is_partition = True
            boot_is_encrypted = part.get("fsName") in ("luks", "luks2")

    if fw_type != "efi" and ((boot_is_partition and boot_is_encrypted) or (root_is_encrypted and not boot_is_partition)):
        status = _("Setting up disk encryption")
        libcalamares.job.setprogress(0.02)
        inst.append('  boot.initrd.secrets = { "/boot/crypto_keyfile.bin" = null; };')
        inst.append("  boot.loader.grub.enableCryptodisk = true;")
        try:
            sh(["mkdir", "-p", root + "/boot"])
            sh(["chmod", "0700", root + "/boot"])
            sh(["dd", "bs=512", "count=4", "if=/dev/random", "of=" + root + "/boot/crypto_keyfile.bin", "iflag=fullblock"])
            sh(["chmod", "600", root + "/boot/crypto_keyfile.bin"])
        except subprocess.CalledProcessError:
            return (_("Failed to create /boot/crypto_keyfile.bin"), _("Check if you have enough free space on your partition."))
        for part in partitions:
            if part.get("claimed") is True and part.get("fsName") in ("luks", "luks2") and part.get("device"):
                inst.append('  boot.initrd.luks.devices."{}".keyFile = "/boot/crypto_keyfile.bin";'.format(part["luksMapperName"]))
                try:
                    sh(["cryptsetup", "luksConvertKey", "--hash", "sha256", "--pbkdf", "pbkdf2", part["device"]], part["luksPassphrase"])
                    sh(["cryptsetup", "luksAddKey", "--hash", "sha256", "--pbkdf", "pbkdf2", part["device"], root + "/boot/crypto_keyfile.bin"], part["luksPassphrase"])
                except subprocess.CalledProcessError:
                    return (_("cryptsetup failed"), _("Failed to add {} to /boot/crypto_keyfile.bin").format(part["luksMapperName"]))

    installer_nix = "# Written by the TLTnix installer: boot loader and disk encryption\n# settings for this machine.\n{lib, ...}: {\n" + "\n".join(inst) + "\n}\n"

    # ---- choices
    status = _("Applying your choices")
    libcalamares.job.setprogress(0.04)
    desktop = choice(gs, "packagechooser_desktop")
    theme = choice(gs, "packagechooser_theme")
    color_scheme = choice(gs, "packagechooser_colorscheme")
    terminal = choice(gs, "packagechooser_terminal")
    editor = choice(gs, "packagechooser_editor")
    browser = choice(gs, "packagechooser_browser")
    file_manager = choice(gs, "packagechooser_filemanager")
    gpu = choice(gs, "packagechooser_gpu")
    ai_choice = choice(gs, "packagechooser_ai")
    local_ai = ai_choice in ("localai", "localai-images")
    local_ai_images = ai_choice == "localai-images"

    detected, pci_ids, rocm = detect_gpu()
    profile = detected if gpu == "auto" else gpu

    timezone = "UTC"
    if gs.value("locationRegion") and gs.value("locationZone"):
        timezone = "{}/{}".format(gs.value("locationRegion"), gs.value("locationZone"))
    locale = "en_US.UTF-8"
    if gs.value("localeConf") and gs.value("localeConf").get("LANG"):
        locale = gs.value("localeConf")["LANG"].split("/")[0]
    kb_layout = gs.value("keyboardLayout") or "us"
    kb_variant = gs.value("keyboardVariant") or ""
    vconsole = console_keymap(gs)
    host_id = os.urandom(4).hex()

    # ---- hardware.nix
    status = _("Detecting hardware")
    libcalamares.job.setprogress(0.06)
    try:
        hardware = subprocess.check_output(
            ["pkexec", "nixos-generate-config", "--root", root, "--show-hardware-config"], stderr=subprocess.PIPE
        ).decode("utf-8")
    except subprocess.CalledProcessError as e:
        return (_("nixos-generate-config failed"), (e.stderr or b"").decode("utf-8"))
    hardware = fix_btrfs_subvolumes(hardware, partitions)

    # ---- copy TLTnix to ~/tltnix and create hosts/<hostname>
    status = _("Copying TLTnix")
    libcalamares.job.setprogress(0.08)
    home = os.path.join(root, "home", username)
    flake = os.path.join(home, "tltnix")
    hostdir = os.path.join(flake, "hosts", hostname)
    try:
        sh(["mkdir", "-p", home])
        # Keep the executable flag on scripts (so ~/tltnix matches the public
        # release exactly), but make everything writable.
        sh(["cp", "-rL", "--preserve=mode", "--no-preserve=ownership", TLTNIX_SRC, flake])
        sh(["chmod", "-R", "u+w", flake])
        sh(["mkdir", "-p", hostdir])
        sh(["cp", os.path.join(flake, "hosts/_template/host-packages.nix"), hostdir])
    except subprocess.CalledProcessError as e:
        return (_("Could not copy TLTnix"), str(e))

    with open(os.path.join(TLTNIX_SRC, "hosts/_template/variables.nix")) as f:
        variables = f.read()
    subs = {
        "USERNAME": nix_str(username),
        "FULLNAME": nix_str(fullname),
        "PROFILE": profile,
        "DESKTOP": desktop,
        "THEME": theme,
        "COLORSCHEME": color_scheme,
        "TERMINAL": terminal,
        "EDITOR": editor,
        "BROWSER": browser,
        "FILEMANAGER": file_manager,
        "TIMEZONE": nix_str(timezone),
        "LOCALE": nix_str(locale),
        "KBLAYOUT": nix_str(kb_layout),
        "KBVARIANT": nix_str(kb_variant),
        "CONSOLEKEYMAP": nix_str(vconsole),
        "LOCALAI": "true" if local_ai else "false",
        "LOCALAIIMAGES": "true" if local_ai_images else "false",
        "HOSTID": host_id,
        "FINGERPRINT": "true" if detect_fingerprint() else "false",
    }
    for key, value in subs.items():
        variables = variables.replace("@{}@".format(key), value)
    extra = []
    for key in ("intelID", "amdgpuID", "nvidiaID"):
        if pci_ids.get(key):
            variables = re.sub(r'(\n\s*{} = )"[^"]*";'.format(key), r'\g<1>"{}";'.format(pci_ids[key]), variables)
    if local_ai and profile == "amd" and rocm:
        extra.append('  rocmOverrideGfx = "{}"; # set by the installer for this AMD card'.format(rocm))
    if extra:
        variables = variables.rstrip().rstrip("}") + "\n" + "\n".join(extra) + "\n}\n"
    leftover = re.findall(r"@[A-Z]+@", variables)
    if leftover:
        return (_("Installer bug"), _("Unfilled settings: {}").format(", ".join(leftover)))

    default_nix = (
        "# This machine. Created by the TLTnix installer.\n"
        "{...}: {\n  imports = [\n    ./hardware.nix\n    ./installer.nix\n    ./host-packages.nix\n  ];\n}\n"
    )
    write_file(os.path.join(hostdir, "default.nix"), default_nix)
    write_file(os.path.join(hostdir, "variables.nix"), variables)
    write_file(os.path.join(hostdir, "hardware.nix"), hardware)
    write_file(os.path.join(hostdir, "installer.nix"), installer_nix)

    # Make ~/tltnix a git repo (flakes only see tracked files), with the
    # public TLTnix repo as `upstream` for later updates.
    try:
        git = ["git", "-C", flake, "-c", "safe.directory=*", "-c", "user.name=TLTnix installer", "-c", "user.email=installer@tltnix.invalid"]
        sh(git + ["init", "-q", "-b", "main"])
        sh(git + ["remote", "add", "upstream", PUBLIC_REPO])
        sh(git + ["add", "-A"])
        sh(git + ["commit", "-q", "-m", "TLTnix install: {}".format(hostname)])
    except subprocess.CalledProcessError as e:
        return (_("git failed"), str(e))

    # ---- install
    status = _("Installing TLTnix (downloading packages; this can take a while)")
    libcalamares.job.setprogress(INSTALL_PROGRESS_START)
    try:
        subprocess.check_output(["pkexec", "chmod", "755", root], stderr=subprocess.STDOUT)
    except subprocess.CalledProcessError as e:
        libcalamares.utils.warning("Failed to set permissions on {}: {}".format(root, e.output))

    cmd = ["pkexec"]
    cmd.extend(generateProxyStrings())
    cmd.extend([
        "nixos-install",
        "--no-root-passwd",
        "--no-channel-copy",
        "--root", root,
        "--flake", "{}#{}".format(flake, hostname),
        "--log-format", "internal-json",
        "--option", "build-dir", "/nix/var/nix/builds",
        "--option", "accept-flake-config", "false",
    ])

    progress = NixProgress()
    output = ""
    try:
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        while True:
            line = proc.stdout.readline().decode("utf-8", errors="replace")
            if not line:
                break
            was_json = progress.handle(line)
            if not was_json:
                output += line
            for log_line in progress.log_messages:
                output += log_line + "\n"
                libcalamares.utils.debug("nixos-install: {}".format(log_line))
            progress.log_messages.clear()
            if not was_json:
                libcalamares.utils.debug("nixos-install: {}".format(line.strip()))
            libcalamares.job.setprogress(INSTALL_PROGRESS_START + progress.fraction * (INSTALL_PROGRESS_END - INSTALL_PROGRESS_START))
        if proc.wait() != 0:
            return (_("nixos-install failed"), _(output[-4000:]))
    except Exception as e:
        return (_("nixos-install failed"), str(e))

    # Hand ~/tltnix to the new user only now: nixos-install runs as root, and
    # git refuses to read a repository owned by someone else.
    # First normal user on NixOS gets uid 1000, group users (100).
    try:
        sh(["chown", "-R", "1000:100", home])
    except subprocess.CalledProcessError as e:
        libcalamares.utils.warning("chown {} failed: {}".format(home, e))

    libcalamares.job.setprogress(INSTALL_PROGRESS_END)
    return None
