#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Clean-up after Calamares' users job on a TLTnix install.

The users job writes the computer name to /etc/hostname as a plain file.
NixOS manages /etc/hostname itself (networking.hostName, set from the
computer name by the tltnix job), so remove the plain file and let the
first boot create NixOS's own.
"""
import os
import libcalamares


def pretty_name():
    return "Finishing TLTnix setup"


def run():
    root = libcalamares.globalstorage.value("rootMountPoint")
    path = os.path.join(root, "etc/hostname")
    if os.path.lexists(path) and not os.path.islink(path):
        rc = libcalamares.utils.host_env_process_output(["rm", "-f", path], None, "")
        libcalamares.utils.debug("removed plain /etc/hostname (rc={})".format(rc))
    return None
