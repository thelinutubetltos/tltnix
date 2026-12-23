"""Place the TLTnix badge on every screen's desktop (Noctalia sticker widget).

Runs before Noctalia starts. Reads each screen's size (wlr-randr) and writes
~/.config/noctalia/tltnix-badge.toml with one see-through badge per screen,
bottom right, in the same spot and size as on the TLTnix wallpapers. Nothing
is drawn into anyone's pictures: it's a layer above the wallpaper.

  tltnix-desktop-badge        write the badge file
  tltnix-desktop-badge --off  remove it
"""
import json
import os
import re
import shutil
import subprocess
import sys

SOURCE = os.environ.get("TLTNIX_BADGE_IMAGE", "")  # set by the Nix wrapper
# A fixed copy: Noctalia saves the widget (with this path) in its own
# settings, so the path must stay valid across TLTnix updates.
DATA = os.environ.get("XDG_DATA_HOME", os.path.expanduser("~/.local/share"))
IMAGE = os.path.join(DATA, "tltnix", "tltnix-badge.png")
STATE = os.path.join(os.environ.get("XDG_STATE_HOME", os.path.expanduser("~/.local/state")),
                     "noctalia", "settings.toml")
OUT = os.path.join(os.environ.get("XDG_CONFIG_HOME", os.path.expanduser("~/.config")),
                   "noctalia", "tltnix-badge.toml")
# Where the badge sits on the TLTnix wallpapers (as a fraction of the screen).
CX, CY, WIDTH = 0.8385, 0.8345, 0.1094
ASPECT = 860 / 256  # badge image width / height
OPACITY = 0.55


def screens():
    try:
        data = json.loads(subprocess.run(["wlr-randr", "--json"], capture_output=True,
                                         text=True, timeout=10).stdout)
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return []
    found = []
    for o in data:
        if not o.get("enabled", True):
            continue
        mode = next((m for m in o.get("modes", []) if m.get("current")), None)
        if not mode:
            continue
        w, h = mode["width"], mode["height"]
        if o.get("transform", "normal") in ("90", "270", "flipped-90", "flipped-270"):
            w, h = h, w
        scale = o.get("scale") or 1.0
        found.append((o["name"], w / scale, h / scale))
    return found


def repair_saved_copy():
    """Noctalia keeps its own copy of desktop widgets in settings.toml; point
    any saved TLTnix badge at the fixed image path."""
    try:
        with open(STATE) as f:
            text = f.read()
    except OSError:
        return
    new = re.sub(r'image_path = "[^"]*tltnix-badge\.png"', f'image_path = "{IMAGE}"', text)
    # Noctalia measures a sticker as 200x200 before its picture loads and
    # fits that into the box, so the badge's box must be square to get its
    # full width. Square up saved TLTnix badges.
    lines = new.split("\n")
    blocks, table = {}, ""
    for i, line in enumerate(lines):
        s = line.strip()
        if s.startswith("["):
            table = s
        elif table.startswith("[desktop_widgets.widget.tltnix_badge_") and not table.endswith(".settings]"):
            for key in ("box_width", "box_height"):
                if s.startswith(key):
                    blocks.setdefault(table, {})[key] = i
    for idx in blocks.values():
        if "box_width" in idx and "box_height" in idx:
            width = lines[idx["box_width"]].split("=", 1)[1].strip()
            h = lines[idx["box_height"]]
            lines[idx["box_height"]] = h[:len(h) - len(h.lstrip())] + "box_height = " + width
    new = "\n".join(lines)
    if new != text:
        with open(STATE + ".tltnix-new", "w") as f:
            f.write(new)
        os.replace(STATE + ".tltnix-new", STATE)


def main():
    if "--off" in sys.argv[1:]:
        if os.path.exists(OUT):
            os.remove(OUT)
        return 0
    if not os.path.exists(SOURCE):
        return 0
    os.makedirs(os.path.dirname(IMAGE), exist_ok=True)
    shutil.copyfile(SOURCE, IMAGE)
    repair_saved_copy()
    found = screens()
    if not found:
        return 0  # keep whatever was there; try again next login
    parts = ["# Written by TLTnix at login (tltnix-desktop-badge); edits here are replaced.\n"
             "# Turn it off with desktopBadge = false; in your host's variables.nix.\n\n"
             "[desktop_widgets]\nenabled = true\n"]
    for name, w, h in found:
        bw = round(w * WIDTH)
        bh = bw  # square: see repair_saved_copy
        key = "tltnix_badge_" + "".join(c if c.isalnum() else "_" for c in name)
        parts.append(f"""
[desktop_widgets.widget.{key}]
type = "sticker"
output = "{name}"
cx = {round(w * CX, 1)}
cy = {round(h * CY, 1)}
box_width = {float(bw)}
box_height = {float(bh)}
rotation = 0.0

    [desktop_widgets.widget.{key}.settings]
    image_path = "{IMAGE}"
    opacity = {OPACITY}
    background = false
""")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT + ".new", "w") as f:
        f.write("".join(parts))
    os.replace(OUT + ".new", OUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
