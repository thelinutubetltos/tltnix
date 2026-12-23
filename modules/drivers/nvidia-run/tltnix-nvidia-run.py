#!/usr/bin/env python3
"""NVIDIA GPU Starter / NVIDIA GPU Stopper (TLTnix, laptops with Intel or AMD + NVIDIA).

  tltnix-nvidia-run         asks which app to start, then starts it with
                            nvidia-offload (on the NVIDIA graphics chip)
  tltnix-nvidia-run --stop  lists the apps running on the NVIDIA chip, with a
                            Stop button for each

Apps started through nvidia-offload carry __NV_PRIME_RENDER_OFFLOAD=1 in their
environment; that's how the Stop window finds them.
"""
import configparser
import glob
import os
import shlex
import shutil
import signal
import subprocess
import sys

from PySide6.QtCore import Qt, QTimer
from PySide6.QtGui import QIcon
from PySide6.QtWidgets import (
    QApplication, QCompleter, QHBoxLayout, QLabel, QLineEdit, QMessageBox, QPushButton,
    QScrollArea, QVBoxLayout, QWidget,
)

OFFLOAD_VAR = b"__NV_PRIME_RENDER_OFFLOAD=1"


# ---------------------------------------------------------------- app menu

def desktop_dirs():
    data = os.environ.get("XDG_DATA_DIRS", "/run/current-system/sw/share").split(":")
    home = os.environ.get("XDG_DATA_HOME", os.path.expanduser("~/.local/share"))
    return [os.path.join(d, "applications") for d in [home] + data]


def menu_apps():
    """{Name: Exec} for the visible apps in the app menu (first one wins)."""
    apps = {}
    seen = set()
    for d in desktop_dirs():
        for path in sorted(glob.glob(os.path.join(d, "*.desktop"))):
            fid = os.path.basename(path)
            if fid in seen:
                continue
            seen.add(fid)
            cp = configparser.ConfigParser(interpolation=None, strict=False)
            try:
                cp.read(path, encoding="utf-8")
                e = cp["Desktop Entry"]
            except (configparser.Error, KeyError, UnicodeDecodeError):
                continue
            if e.get("Type") != "Application" or e.get("NoDisplay") == "true" \
                    or e.get("Hidden") == "true" or not e.get("Exec"):
                continue
            name = e.get("Name")
            if name and name not in apps:
                apps[name] = e["Exec"]
    return apps


def exec_to_argv(exec_line):
    """Desktop-file Exec= to argv, without the %f/%U/... placeholders."""
    try:
        parts = shlex.split(exec_line)
    except ValueError:
        parts = exec_line.split()
    return [p for p in parts if not (len(p) == 2 and p.startswith("%"))]


# ------------------------------------------------------------ running apps

def offloaded():
    """[(pid, name)] of this user's apps started on the NVIDIA chip, without
    their helper processes (children that inherited the setting)."""
    me = os.getuid()
    found = {}
    for env_path in glob.glob("/proc/[0-9]*/environ"):
        pid = int(env_path.split("/")[2])
        try:
            if os.stat(env_path).st_uid != me:
                continue
            with open(env_path, "rb") as f:
                if OFFLOAD_VAR not in f.read().split(b"\0"):
                    continue
            with open(f"/proc/{pid}/stat") as f:
                stat = f.read()
            ppid = int(stat.rsplit(")", 1)[1].split()[1])
            with open(f"/proc/{pid}/comm") as f:
                name = f.read().strip()
            found[pid] = (ppid, name)
        except (OSError, ValueError, IndexError):
            continue
    roots = [(pid, name) for pid, (ppid, name) in found.items() if ppid not in found]
    return sorted(roots, key=lambda x: x[1].lower())


def pretty(name):
    return name.removeprefix(".").removesuffix("-wrapped").removesuffix("-wrappe")


# ----------------------------------------------------------------- windows

class RunWindow(QWidget):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("NVIDIA GPU Starter")
        self.apps = menu_apps()
        title = QLabel("Run an app on the NVIDIA graphics chip")
        title.setStyleSheet("font-size: 16px; font-weight: bold;")
        info = QLabel("For games and heavy apps (3D, video editing). Everything else "
                      "runs fine on the normal graphics.", wordWrap=True)
        self.name = QLineEdit(placeholderText="App name, e.g. Blender, Steam")
        comp = QCompleter(sorted(self.apps, key=str.lower))
        comp.setCaseSensitivity(Qt.CaseInsensitive)
        comp.setFilterMode(Qt.MatchContains)
        self.name.setCompleter(comp)
        self.name.returnPressed.connect(self.run)
        run = QPushButton("Run")
        run.setDefault(True)
        run.clicked.connect(self.run)
        stop = QPushButton("Stop an app…")
        stop.clicked.connect(self.open_stop)
        row = QHBoxLayout()
        row.addWidget(stop)
        row.addStretch()
        row.addWidget(run)
        lay = QVBoxLayout(self)
        for w in (title, info, self.name):
            lay.addWidget(w)
        lay.addLayout(row)
        self.resize(460, 170)

    def open_stop(self):
        self.stopwin = StopWindow()
        self.stopwin.show()

    def run(self):
        text = self.name.text().strip()
        if not text:
            return
        # A name from the app menu (any case), else a command typed directly.
        match = next((n for n in self.apps if n.lower() == text.lower()), None)
        argv = exec_to_argv(self.apps[match]) if match else shlex.split(text)
        if not argv or not shutil.which(argv[0]):
            QMessageBox.warning(self, "NVIDIA GPU Starter",
                                f"Couldn't find an app called \"{text}\". Pick one from the list "
                                "that appears while you type.")
            return
        subprocess.Popen(["nvidia-offload", *argv], start_new_session=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.close()


class StopWindow(QWidget):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("NVIDIA GPU Stopper")
        title = QLabel("Apps running on the NVIDIA graphics chip")
        title.setStyleSheet("font-size: 16px; font-weight: bold;")
        self.scroll = QScrollArea(widgetResizable=True)
        close = QPushButton("Close")
        close.clicked.connect(self.close)
        row = QHBoxLayout()
        row.addStretch()
        row.addWidget(close)
        lay = QVBoxLayout(self)
        lay.addWidget(title)
        lay.addWidget(self.scroll)
        lay.addLayout(row)
        self.resize(460, 320)
        self.shown = None
        self.timer = QTimer(self, interval=2000, timeout=self.refresh)
        self.timer.start()
        self.refresh()

    def refresh(self):
        apps = offloaded()
        if apps == self.shown:
            return
        self.shown = apps
        inner = QWidget()
        v = QVBoxLayout(inner)
        if not apps:
            v.addWidget(QLabel("Nothing is running on the NVIDIA chip right now."))
        for pid, name in apps:
            r = QHBoxLayout()
            r.addWidget(QLabel(pretty(name)))
            r.addStretch()
            b = QPushButton("Stop")
            b.clicked.connect(lambda _=False, p=pid, n=name: self.stop(p, n))
            r.addWidget(b)
            v.addLayout(r)
        v.addStretch()
        self.scroll.setWidget(inner)

    def stop(self, pid, name):
        try:
            os.kill(pid, signal.SIGTERM)  # ask it to close normally
        except ProcessLookupError:
            pass
        # Still there after 4 seconds (frozen)? Force it.
        QTimer.singleShot(4000, lambda: self.force(pid, name))
        QTimer.singleShot(300, self.refresh)

    def force(self, pid, name):
        try:
            with open(f"/proc/{pid}/comm") as f:
                if f.read().strip() != name:
                    return  # the number belongs to something else by now
            os.kill(pid, signal.SIGKILL)
        except (OSError, ProcessLookupError):
            pass
        self.refresh()


def main():
    app = QApplication(sys.argv)
    stop = "--stop" in sys.argv[1:]
    app.setDesktopFileName("tltnix-nvidia-stop" if stop else "tltnix-nvidia-run")
    w = StopWindow() if stop else RunWindow()
    w.setWindowIcon(QIcon.fromTheme("nvidia", QIcon.fromTheme("video-display")))
    w.show()
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
