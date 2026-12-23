#!/usr/bin/env python3
"""TLTnix Displays: simple screen settings for Hyprland.

One box per screen with plain choices (resolution, refresh rate, size,
rotation and, with more than one screen, where it sits and whether it's on).
Apply saves them to ~/.config/hypr/monitors.lua (read by TLTnix's Hyprland
config, see ../lua/monitors.lua), reloads Hyprland and asks "Keep these
settings?"; without an answer it goes back after 15 seconds, so a black or
unreadable screen fixes itself.
"""
import json
import os
import shutil
import subprocess
import sys

from PySide6.QtCore import Qt, QTimer
from PySide6.QtGui import QIcon
from PySide6.QtWidgets import (
    QApplication, QCheckBox, QComboBox, QDialog, QFormLayout, QGroupBox, QHBoxLayout,
    QLabel, QMessageBox, QPushButton, QScrollArea, QVBoxLayout, QWidget,
)

USER_FILE = os.path.expanduser("~/.config/hypr/monitors.lua")
HEADER = "-- Written by TLTnix Displays. Change these settings in the Displays app.\n"
REVERT_SECONDS = 15
# Sizes offered (as Hyprland scales); only the ones that divide the
# resolution evenly are shown, since Hyprland rejects the others.
SCALES = [1.0, 1.25, 1.5, 1.6, 1.75, 2.0, 2.4, 2.5, 3.0]
ROTATIONS = [("Normal", 0), ("Turned 90°", 1), ("Upside down", 2), ("Turned 270°", 3)]
PLACES = [("To the right of", "auto-right"), ("To the left of", "auto-left"),
          ("Above", "auto-up"), ("Below", "auto-down")]


def hyprctl(*args):
    return subprocess.run(["hyprctl", *args], capture_output=True, text=True).stdout


def monitors():
    try:
        return json.loads(hyprctl("-j", "monitors", "all"))
    except json.JSONDecodeError:
        return []


def parse_modes(mon):
    """{(w, h): [rates…]} from strings like '1920x1080@59.93Hz', biggest first."""
    modes = {}
    for m in mon.get("availableModes", []):
        try:
            res, rate = m.rstrip("Hz").split("@")
            w, h = (int(x) for x in res.split("x"))
            modes.setdefault((w, h), []).append(float(rate))
        except ValueError:
            continue
    if not modes:  # e.g. a disabled screen that reports nothing
        modes[(mon["width"], mon["height"])] = [mon.get("refreshRate", 60.0)]
    for rates in modes.values():
        rates.sort(reverse=True)
    return dict(sorted(modes.items(), key=lambda kv: kv[0][0] * kv[0][1], reverse=True))


def valid_scales(w, h):
    out = [s for s in SCALES if (w / s).is_integer() and (h / s).is_integer() and w / s >= 960]
    return out or [1.0]


def output_id(mon):
    """Built-in panels by connector name; external screens by their description,
    so the settings follow the screen to any port or dock."""
    if mon["name"].startswith(("eDP", "LVDS", "DSI")) or not mon.get("description"):
        return mon["name"]
    return "desc:" + mon["description"]


def friendly_name(mon):
    if mon["name"].startswith(("eDP", "LVDS", "DSI")):
        return "Built-in screen"
    desc = " ".join(x for x in (mon.get("make"), mon.get("model")) if x and x != "Unknown")
    return desc or mon["name"]


class ScreenBox(QGroupBox):
    def __init__(self, mon, others, is_main, several):
        super().__init__(friendly_name(mon))
        self.mon = mon
        self.is_main = is_main
        self.modes = parse_modes(mon)
        form = QFormLayout(self)

        self.on = QCheckBox("Use this screen")
        self.on.setChecked(not mon.get("disabled", False))
        if several:
            form.addRow(self.on)

        self.res = QComboBox()
        for (w, h) in self.modes:
            self.res.addItem(f"{w} × {h}", (w, h))
        cur = (mon["width"], mon["height"])
        if cur in self.modes:
            self.res.setCurrentIndex(list(self.modes).index(cur))
        self.res.currentIndexChanged.connect(self.fill_rate_and_size)
        form.addRow("Resolution", self.res)

        self.rate = QComboBox()
        form.addRow("Refresh rate", self.rate)
        self.size = QComboBox()
        form.addRow("Size of text and apps", self.size)
        self.fill_rate_and_size(keep_current=True)

        self.rot = QComboBox()
        for label, code in ROTATIONS:
            self.rot.addItem(label, code)
        codes = [c for _, c in ROTATIONS]
        t = mon.get("transform", 0)
        self.rot.setCurrentIndex(codes.index(t) if t in codes else 0)
        form.addRow("Rotation", self.rot)

        self.place = None
        if several and not is_main:
            self.place = QComboBox()
            for label, val in PLACES:
                self.place.addItem(f"{label} the main screen", val)
            main = others[0] if others else None
            if main:  # guess the current side from where it is now
                dx, dy = mon["x"] - main["x"], mon["y"] - main["y"]
                guess = ("auto-right" if dx > 0 else "auto-left") if abs(dx) >= abs(dy) \
                    else ("auto-down" if dy > 0 else "auto-up")
                self.place.setCurrentIndex([v for _, v in PLACES].index(guess))
            form.addRow("Where it is", self.place)
        elif several:
            form.addRow(QLabel("This is the main screen."))

        self.on.toggled.connect(self.update_enabled)
        self.update_enabled()

    def fill_rate_and_size(self, *_, keep_current=False):
        w, h = self.res.currentData()
        self.rate.clear()
        for r in self.modes[(w, h)]:
            self.rate.addItem(f"{round(r)} Hz", r)
        if keep_current:
            rates = self.modes[(w, h)]
            near = min(range(len(rates)), key=lambda i: abs(rates[i] - self.mon.get("refreshRate", 60)))
            self.rate.setCurrentIndex(near)
        old = self.size.currentData() if not keep_current else self.mon.get("scale", 1.0)
        self.size.clear()
        scales = valid_scales(w, h)
        for s in scales:
            self.size.addItem(f"{round(s * 100)}%", s)
        best = min(range(len(scales)), key=lambda i: abs(scales[i] - (old or 1.0)))
        self.size.setCurrentIndex(best)

    def update_enabled(self):
        for wdg in (self.res, self.rate, self.size, self.rot, self.place):
            if wdg is not None:
                wdg.setEnabled(self.on.isChecked())

    def lua(self):
        props = [f'    output = "{output_id(self.mon)}"']
        if not self.on.isChecked():
            props.append("    disabled = true")
        else:
            w, h = self.res.currentData()
            props += [f'    mode = "{w}x{h}@{self.rate.currentData():.3f}"',
                      f'    position = "{"0x0" if self.is_main else self.place.currentData() if self.place else "auto"}"',
                      f"    scale = {self.size.currentData()}"]
            if self.rot.currentData():
                props.append(f"    transform = {self.rot.currentData()}")
        return "hl.monitor({\n" + ",\n".join(props) + "\n})\n"


class KeepDialog(QDialog):
    """'Keep these settings?' with a countdown that goes back by itself."""

    def __init__(self, parent):
        super().__init__(parent)
        self.setWindowTitle("Keep these display settings?")
        self.left = REVERT_SECONDS
        self.label = QLabel(alignment=Qt.AlignCenter)
        keep = QPushButton("Keep")
        keep.setDefault(True)
        keep.clicked.connect(self.accept)
        back = QPushButton("Go back")
        back.clicked.connect(self.reject)
        row = QHBoxLayout()
        row.addWidget(back)
        row.addWidget(keep)
        lay = QVBoxLayout(self)
        lay.addWidget(self.label)
        lay.addLayout(row)
        self.timer = QTimer(self, interval=1000, timeout=self.tick)
        self.timer.start()
        self.tick(first=True)

    def tick(self, first=False):
        if not first:
            self.left -= 1
        if self.left <= 0:
            self.reject()
            return
        self.label.setText(f"Going back to the previous settings in {self.left} seconds.")


class Window(QWidget):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("Displays")
        self.setWindowIcon(QIcon.fromTheme("preferences-desktop-display"))
        self.resize(520, 560)
        self.lay = QVBoxLayout(self)
        title = QLabel("Displays")
        title.setStyleSheet("font-size: 20px; font-weight: bold;")
        self.lay.addWidget(title)
        self.scroll = QScrollArea(widgetResizable=True)
        self.lay.addWidget(self.scroll)
        buttons = QHBoxLayout()
        reset = QPushButton("Reset to automatic")
        reset.setToolTip("Forget the settings made here and let TLTnix choose.")
        reset.clicked.connect(self.reset)
        apply = QPushButton("Apply")
        apply.setDefault(True)
        apply.clicked.connect(self.apply)
        buttons.addWidget(reset)
        buttons.addStretch()
        buttons.addWidget(apply)
        self.lay.addLayout(buttons)
        self.load()

    def load(self):
        mons = monitors()
        inner = QWidget()
        v = QVBoxLayout(inner)
        self.boxes = []
        if not mons:
            v.addWidget(QLabel("No screens found. Is Hyprland running?"))
        # Main screen: the one at the top-left (0,0), else the first.
        mons.sort(key=lambda m: (m.get("disabled", False), (m["x"], m["y"]) != (0, 0), m["id"]))
        several = len(mons) > 1
        for i, m in enumerate(mons):
            box = ScreenBox(m, mons[:1], i == 0, several)
            self.boxes.append(box)
            v.addWidget(box)
        v.addStretch()
        self.scroll.setWidget(inner)

    def write(self, text):
        os.makedirs(os.path.dirname(USER_FILE), exist_ok=True)
        if text is None:
            if os.path.exists(USER_FILE):
                os.remove(USER_FILE)
        else:
            with open(USER_FILE + ".new", "w") as f:
                f.write(text)
            os.replace(USER_FILE + ".new", USER_FILE)
        hyprctl("reload")

    def try_settings(self, text):
        """Apply text (None = automatic); keep it only if the user says so."""
        before = open(USER_FILE).read() if os.path.exists(USER_FILE) else None
        if text == before:
            return
        self.write(text)
        self.update_badge()
        if KeepDialog(self).exec() != QDialog.Accepted:
            self.write(before)
            self.update_badge()
        QTimer.singleShot(500, self.load)

    @staticmethod
    def update_badge():
        """Re-place the TLTnix desktop badge for the new size (if installed)."""
        if shutil.which("tltnix-desktop-badge"):
            subprocess.Popen(["sh", "-c", "sleep 1; tltnix-desktop-badge"],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def apply(self):
        if self.boxes and not any(b.on.isChecked() for b in self.boxes):
            QMessageBox.warning(self, "Displays", "At least one screen has to stay on.")
            return
        self.try_settings(HEADER + "".join(b.lua() for b in self.boxes))

    def reset(self):
        self.try_settings(None)


def main():
    app = QApplication(sys.argv)
    app.setDesktopFileName("tltnix-displays")
    if not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        QMessageBox.information(None, "Displays",
                                "This Displays app is for Hyprland. On this desktop, use its own "
                                "display settings.")
        return 1
    w = Window()
    w.show()
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
