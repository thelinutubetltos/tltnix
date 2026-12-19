#!/usr/bin/env python3
"""TLTnix Theme: pick any of the TLTnix color schemes and Dark/Light after
installing. Saves the choice in ~/tltnix/hosts/<host>/variables.nix (the same
settings the installer writes), rebuilds the system so every app follows it
(Stylix, Plasma, COSMIC, Noctalia), then switches the running desktop over.
"""
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import urllib.parse

from PySide6.QtCore import QProcess, Qt, QTimer
from PySide6.QtGui import QPixmap
from PySide6.QtWidgets import (
    QApplication, QButtonGroup, QHBoxLayout, QLabel, QLineEdit, QListWidget,
    QListWidgetItem, QMessageBox, QPlainTextEdit, QPushButton, QRadioButton,
    QVBoxLayout, QWidget,
)

CATALOG = json.load(open(os.environ["TLTNIX_THEME_CATALOG"]))
PREVIEWS = os.environ["TLTNIX_THEME_PREVIEWS"]
DEFAULT_ID = "catppuccin-macchiato-mauve"
HOME = os.path.expanduser("~")
FLAKE = os.environ.get("TLTNIX_FLAKE", os.path.join(HOME, "tltnix"))


def host_name():
    """The flake host for this machine: hosts/<hostname>, else the only host."""
    hosts = [h for h in os.listdir(os.path.join(FLAKE, "hosts"))
             if not h.startswith("_") and os.path.exists(os.path.join(FLAKE, "hosts", h, "variables.nix"))]
    name = socket.gethostname()
    if name in hosts:
        return name
    return hosts[0] if len(hosts) == 1 else None


def read_setting(text, key, default):
    m = re.search(r'^\s*%s\s*=\s*"([^"]*)"\s*;' % re.escape(key), text, re.M)
    return m.group(1) if m else default


def write_setting(text, key, value):
    line = '  %s = "%s";' % (key, value)
    pattern = re.compile(r'^\s*%s\s*=\s*"[^"]*"\s*;' % re.escape(key), re.M)
    if pattern.search(text):
        return pattern.sub(lambda m: line, text, count=1)
    # Not set yet: add it right after the opening brace.
    return re.sub(r"\{\n", lambda m: "{\n" + line + "\n", text, count=1)


def desktop_kind():
    d = (os.environ.get("XDG_CURRENT_DESKTOP", "") + ":" + os.environ.get("XDG_SESSION_DESKTOP", "")).lower()
    if "kde" in d or "plasma" in d:
        return "plasma"
    if "cosmic" in d:
        return "cosmic"
    for name in ("hyprland", "niri", "sway", "xfce", "cinnamon"):
        if name in d:
            return name
    return "other"


def run(cmd):
    try:
        subprocess.run(cmd, check=False, timeout=60)
    except (OSError, subprocess.SubprocessError):
        pass


def apply_live(scheme_id, mode):
    """Switch the running desktop to the new scheme (after the rebuild)."""
    s = CATALOG[scheme_id]
    kind = desktop_kind()
    if kind in ("hyprland", "niri", "sway") and shutil.which("noctalia"):
        if s["source"] == "community":
            state = os.path.join(os.environ.get("XDG_STATE_HOME", os.path.join(HOME, ".local/state")),
                                 "noctalia", "community-palettes")
            os.makedirs(state, exist_ok=True)
            dest = os.path.join(state, urllib.parse.quote(s["name"]) + ".json")
            shutil.copyfile(s["file"], dest)
            os.chmod(dest, 0o644)
        run(["noctalia", "msg", "color-scheme-set", s["source"], s["name"]])
        run(["noctalia", "msg", "theme-mode-set", mode])
    elif kind == "plasma":
        if scheme_id == DEFAULT_ID:
            lnf = "Catppuccin-Macchiato-Mauve" if mode == "dark" else "Catppuccin-Latte-Mauve"
        else:
            lnf = "org.tltnix.desktop"
        run(["plasma-apply-lookandfeel", "--apply", lnf])
        if scheme_id != DEFAULT_ID:
            # The scheme file keeps its name, so switch away and back to
            # make Plasma reload its colors.
            run(["plasma-apply-colorscheme", "BreezeDark" if mode == "dark" else "BreezeLight"])
            run(["plasma-apply-colorscheme", "TLTnix"])
    elif kind == "cosmic":
        write_cosmic(s, mode)
    elif kind in ("xfce", "cinnamon"):
        reload_gtk_theme(kind)
        if kind == "xfce":
            set_xfce_panel_color(json.load(open(s["file"]))[mode]["surface_container"])


def set_xfce_panel_color(hexcolor):
    """Xfce panels get the scheme's color directly (the GTK theme has none)."""
    q = ["xfconf-query", "-c", "xfce4-panel"]
    listing = subprocess.run(q + ["-l"], capture_output=True, text=True).stdout
    panels = sorted(set(re.findall(r"^(/panels/panel-\d+)", listing, re.M)))
    rgb = [str(int(hexcolor.lstrip("#")[i:i + 2], 16) / 255.0) for i in (0, 2, 4)]
    for p in panels:
        run(q + ["-p", p + "/background-style", "-n", "-t", "uint", "-s", "1"])
        run(q + ["-p", p + "/background-rgba", "-n"] + ["-t", "double"] * 4
            + [a for v in rgb + ["1"] for a in ("-s", v)])


def reload_gtk_theme(kind):
    """The rebuild rewrote the GTK theme's colors; switch the theme away and
    back so open windows redraw with them."""
    if kind == "xfce":
        get = ["xfconf-query", "-c", "xsettings", "-p", "/Net/ThemeName"]
        name = subprocess.run(get, capture_output=True, text=True).stdout.strip()
        if name:
            run(get + ["-s", "Default"])
            run(get + ["-s", name])
    else:
        key = ["org.cinnamon.desktop.interface", "gtk-theme"]
        name = subprocess.run(["gsettings", "get"] + key, capture_output=True, text=True).stdout.strip().strip("'")
        if name:
            run(["gsettings", "set"] + key + ["Adwaita"])
            run(["gsettings", "set"] + key + [name])


def write_cosmic(s, mode):
    pal = json.load(open(s["file"]))[mode]

    def chan(h, i):
        return "%.6f" % (int(h.lstrip("#")[i:i + 2], 16) / 255.0)

    def rgb(h):
        return "(red: %s, green: %s, blue: %s)" % (chan(h, 0), chan(h, 2), chan(h, 4))

    def rgba(h):
        return "(red: %s, green: %s, blue: %s, alpha: 1.0)" % (chan(h, 0), chan(h, 2), chan(h, 4))

    cfg = os.path.join(os.environ.get("XDG_CONFIG_HOME", os.path.join(HOME, ".config")), "cosmic")
    builder = "com.system76.CosmicTheme.%s.Builder/v1" % ("Dark" if mode == "dark" else "Light")
    files = {
        "com.system76.CosmicTheme.Mode/v1/is_dark": "true" if mode == "dark" else "false",
        builder + "/accent": "Some(%s)" % rgb(pal["primary"]),
        builder + "/bg_color": "Some(%s)" % rgba(pal["surface"]),
        builder + "/primary_container_bg": "Some(%s)" % rgba(pal["surface_container"]),
        builder + "/text_tint": "Some(%s)" % rgb(pal["on_surface"]),
        builder + "/neutral_tint": "Some(%s)" % rgb(pal["on_surface_variant"]),
        builder + "/destructive": "Some(%s)" % rgb(pal["error"]),
    }
    for rel, value in files.items():
        path = os.path.join(cfg, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(value)


class Window(QWidget):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("TLTnix Theme")
        self.resize(1100, 640)
        self.host = host_name()
        self.vars_path = os.path.join(FLAKE, "hosts", self.host or "", "variables.nix")
        text = open(self.vars_path).read() if self.host else ""
        self.current = read_setting(text, "colorScheme", DEFAULT_ID)
        current_mode = read_setting(text, "theme", "dark")

        self.search = QLineEdit(placeholderText="Search %d color schemes…" % len(CATALOG))
        self.list = QListWidget()
        for sid, s in sorted(CATALOG.items(), key=lambda kv: (kv[0] != DEFAULT_ID, kv[1]["name"].lower())):
            label = s["name"] + ("  (TLTnix default)" if sid == DEFAULT_ID else "")
            if sid == self.current:
                label += "  ✓ current"
            item = QListWidgetItem(label)
            item.setData(Qt.UserRole, sid)
            self.list.addItem(item)
        self.preview = QLabel(alignment=Qt.AlignCenter)
        self.preview.setMinimumSize(640, 360)
        self.caption = QLabel("Left: dark version. Right: light version.", alignment=Qt.AlignCenter)

        self.dark = QRadioButton("Dark")
        self.light = QRadioButton("Light")
        (self.dark if current_mode == "dark" else self.light).setChecked(True)
        modes = QButtonGroup(self)
        modes.addButton(self.dark)
        modes.addButton(self.light)
        self.apply = QPushButton("Apply")
        self.apply.setDefault(True)
        self.log = QPlainTextEdit(readOnly=True)
        self.log.setMaximumBlockCount(400)
        self.log.hide()
        self.status = QLabel()

        left = QVBoxLayout()
        left.addWidget(self.search)
        left.addWidget(self.list)
        row = QHBoxLayout()
        row.addWidget(QLabel("Mode:"))
        row.addWidget(self.dark)
        row.addWidget(self.light)
        row.addStretch()
        row.addWidget(self.apply)
        right = QVBoxLayout()
        right.addWidget(self.preview, 1)
        right.addWidget(self.caption)
        right.addLayout(row)
        right.addWidget(self.status)
        right.addWidget(self.log, 1)
        top = QHBoxLayout(self)
        top.addLayout(left, 1)
        top.addLayout(right, 2)

        self.search.textChanged.connect(self.filter)
        self.list.currentItemChanged.connect(self.show_preview)
        self.apply.clicked.connect(self.start)
        for i in range(self.list.count()):
            if self.list.item(i).data(Qt.UserRole) == self.current:
                self.list.setCurrentRow(i)
                break

        if not self.host:
            self.apply.setEnabled(False)
            self.status.setText("Could not find this computer's settings in %s/hosts." % FLAKE)

    def filter(self, text):
        t = text.lower()
        for i in range(self.list.count()):
            item = self.list.item(i)
            item.setHidden(t not in item.text().lower())

    def show_preview(self, item):
        if not item:
            return
        pix = QPixmap(os.path.join(PREVIEWS, item.data(Qt.UserRole) + ".jpg"))
        self.preview.setPixmap(pix.scaled(self.preview.size(), Qt.KeepAspectRatio, Qt.SmoothTransformation))

    def resizeEvent(self, event):
        super().resizeEvent(event)
        self.show_preview(self.list.currentItem())

    def start(self):
        item = self.list.currentItem()
        if not item:
            return
        self.choice = item.data(Qt.UserRole)
        self.mode = "dark" if self.dark.isChecked() else "light"
        text = open(self.vars_path).read()
        self.old_text = text
        text = write_setting(text, "colorScheme", self.choice)
        text = write_setting(text, "theme", self.mode)
        with open(self.vars_path, "w") as f:
            f.write(text)

        self.apply.setEnabled(False)
        self.list.setEnabled(False)
        self.log.clear()
        self.log.show()
        self.status.setText("Applying %s (%s)… this takes a few minutes. You'll be asked for your password."
                            % (CATALOG[self.choice]["name"], self.mode))
        self.retried = False
        self.rebuild()

    def rebuild(self):
        self.output = ""
        self.proc = QProcess(self)
        self.proc.setProcessChannelMode(QProcess.MergedChannels)
        self.proc.readyReadStandardOutput.connect(self.read_output)
        self.proc.finished.connect(self.done)
        # pkexec clears the environment; pass PATH on so nix finds git and friends.
        self.proc.start("pkexec", ["env", "PATH=" + os.environ.get("PATH", ""), "nixos-rebuild", "switch", "--flake", "%s#%s" % (FLAKE, self.host)])

    def read_output(self):
        chunk = bytes(self.proc.readAllStandardOutput()).decode(errors="replace")
        self.output += chunk
        self.log.appendPlainText(chunk.rstrip())

    def done(self, code, _status):
        if code != 0 and "authentication agent" in self.output and not self.retried \
                and desktop_kind() in ("hyprland", "niri", "sway"):
            # A system update restarts polkit, which drops the password
            # agent's registration. Restart the agent, give it time to
            # register, and try once more.
            self.retried = True
            self.status.setText("Starting the password prompt…")
            run(["systemctl", "--user", "try-restart", "hyprpolkitagent.service"])
            QTimer.singleShot(3000, self.rebuild)
            return
        self.apply.setEnabled(True)
        self.list.setEnabled(True)
        if code != 0:
            # Put the old settings back so the next rebuild doesn't pick up a
            # half-applied change.
            with open(self.vars_path, "w") as f:
                f.write(self.old_text)
            if "authentication agent" in self.output:
                self.status.setText("The password prompt couldn't open. Log out and back in, then try again. "
                                    "Nothing was changed.")
            else:
                self.status.setText("The rebuild failed or was cancelled, nothing was changed. Details are above.")
            return
        apply_live(self.choice, self.mode)
        self.status.setText("Done: %s (%s). Apps that were already open may need a restart to pick it up."
                            % (CATALOG[self.choice]["name"], self.mode))
        QMessageBox.information(self, "TLTnix Theme", "Your new colors are applied.")


def main():
    app = QApplication(sys.argv)
    app.setApplicationName("TLTnix Theme")
    app.setDesktopFileName("tltnix-theme")
    w = Window()
    w.show()
    sys.exit(app.exec())


if __name__ == "__main__":
    main()
