#!/usr/bin/env python3
"""TLTnix Update: shows whether a TLTnix update is available, what's new, and
installs it with one click (runs `tltnix-update apply`)."""
import os
import subprocess
import sys

from PySide6.QtCore import QProcess, Qt
from PySide6.QtGui import QIcon
from PySide6.QtWidgets import (
    QApplication, QHBoxLayout, QLabel, QPlainTextEdit, QPushButton, QVBoxLayout, QWidget,
)


def restart_needed():
    """True when the running system can't take the update without a restart:
    the kernel, its drivers or driver options differ from what was booted. (The initrd is
    left out: it changes often and is only used while starting up.)"""
    # etc/modprobe.d/nixos.conf: driver options, only read when a driver loads.
    for part in ("kernel", "kernel-modules", "etc/modprobe.d/nixos.conf"):
        booted = os.path.realpath("/run/booted-system/" + part)
        current = os.path.realpath("/run/current-system/" + part)
        if booted != current:
            return True
    return False


def run(*args):
    p = subprocess.run(["tltnix-update", *args], capture_output=True, text=True)
    return p.returncode, (p.stdout + p.stderr).strip()


class Window(QWidget):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("TLTnix Update")
        self.setWindowIcon(QIcon.fromTheme("tltnix"))
        self.resize(640, 480)
        self.title = QLabel(alignment=Qt.AlignCenter)
        self.title.setStyleSheet("font-size: 20px; font-weight: bold;")
        self.info = QLabel(wordWrap=True, alignment=Qt.AlignCenter)
        self.text = QPlainTextEdit(readOnly=True)
        self.button = QPushButton("Update now")
        self.button.setDefault(True)
        self.button.clicked.connect(self.apply)
        # Shown once an update is installed.
        self.restart = QPushButton("Restart now")
        self.restart.clicked.connect(lambda: subprocess.Popen(["systemctl", "reboot"]))
        self.restart.hide()
        buttons = QHBoxLayout()
        buttons.addWidget(self.restart)
        buttons.addWidget(self.button)
        lay = QVBoxLayout(self)
        for w in (self.title, self.info, self.text):
            lay.addWidget(w)
        lay.addLayout(buttons)
        self.check()

    def check(self):
        self.title.setText("Checking for updates…")
        QApplication.processEvents()
        code, out = run("check")
        have = run("version")[1]
        if code == 0:
            new = run("remote-version")[1]
            self.title.setText("Update available: TLTnix %s → %s" % (have, new) if new and have
                               else "An update is available")
            self.info.setText("It brings new TLTnix features and/or security fixes. "
                              "Click Update now; you'll be asked for your password. "
                              "Keep the computer plugged in and online while it runs.")
            self.text.setPlainText("What's new:\n\n" + run("notes")[1])
            self.button.setEnabled(True)
        elif code == 1:
            self.title.setText("TLTnix %s is up to date" % have if have else "TLTnix is up to date")
            self.info.setText("There's nothing to install right now.")
            self.text.setPlainText("Recent TLTnix changes:\n\n" + run("notes")[1])
            self.button.setEnabled(False)
        else:
            self.title.setText("Couldn't check for updates")
            self.info.setText("Check your internet connection and try again later.")
            self.button.setEnabled(False)

    def apply(self):
        self.button.setEnabled(False)
        self.title.setText("Updating…")
        self.info.setText("This can take a while. Don't turn off the computer.")
        self.text.clear()
        self.proc = QProcess(self)
        self.proc.setProcessChannelMode(QProcess.MergedChannels)
        self.proc.readyReadStandardOutput.connect(
            lambda: self.text.appendPlainText(bytes(self.proc.readAllStandardOutput()).decode(errors="replace").rstrip()))
        self.proc.finished.connect(self.done)
        self.proc.start("tltnix-update", ["apply"])

    def done(self, code, _status):
        if code == 0:
            have = run("version")[1]
            self.title.setText("TLTnix %s installed" % have if have else "Update installed")
            if restart_needed():
                self.info.setText("Restart the computer to finish the update, now or whenever it suits you.")
                self.restart.show()
            else:
                self.info.setText("Everything is ready to use. No restart needed.")
            # The update is finished: the button now closes the window.
            self.button.clicked.disconnect()
            self.button.clicked.connect(self.close)
            self.button.setText("Done")
        else:
            self.title.setText("The update didn't finish")
            self.info.setText("Nothing was changed. You can try again later; the details are below.")
            self.button.setText("Try again")
        self.button.setEnabled(True)
        self.button.setFocus()


if __name__ == "__main__":
    app = QApplication(sys.argv)
    app.setDesktopFileName("tltnix-updater")
    w = Window()
    w.show()
    sys.exit(app.exec())
