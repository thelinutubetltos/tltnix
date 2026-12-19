"""Minimize / restore windows on Hyprland 0.57+ (Lua dispatch syntax).

Minimized windows live on the hidden workspace "special:minimized".
Hyprland is the source of truth for what is minimized; we only keep a
small side file per window (thumbnail + the workspace it came from).

Commands:
  minimize          hide the focused window (snapshot taken first)
  show              open the carousel (or restore directly if only one)
  restore ADDRESS   bring one window back to its workspace and focus it
  restore-last      bring back the most recently minimized window
"""

import json
import os
import signal
import subprocess
import sys
import time

SPECIAL = "special:minimized"
STATE = os.path.join(
    os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "hypr-minimized"
)
QML_TEMPLATE = os.environ.get("HYPR_MINIMIZE_QML", "")
PIDFILE = os.path.join(STATE, "carousel.pid")


def hyprctl_json(what):
    out = subprocess.run(
        ["hyprctl", what, "-j"], capture_output=True, text=True, check=True
    ).stdout
    return json.loads(out or "null")


def dispatch(lua):
    subprocess.run(["hyprctl", "dispatch", lua], capture_output=True)


def lua_str(s):
    # JSON string escaping is valid Lua string syntax for our purposes
    return json.dumps(str(s))


def notify(title, body=""):
    subprocess.run(
        ["notify-send", "-a", "Minimize", "-t", "2000", title, body],
        capture_output=True,
    )


def meta_path(addr):
    return os.path.join(STATE, addr + ".json")


def thumb_path(addr):
    return os.path.join(STATE, addr + ".png")


def minimized_clients():
    clients = hyprctl_json("clients") or []
    return [c for c in clients if c["workspace"]["name"] == SPECIAL]


def load_meta(addr):
    try:
        with open(meta_path(addr)) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def cleanup(alive):
    """Drop side files for windows that are no longer minimized."""
    for name in os.listdir(STATE):
        base, ext = os.path.splitext(name)
        if ext in (".json", ".png") and base not in alive:
            try:
                os.remove(os.path.join(STATE, name))
            except OSError:
                pass


def cmd_minimize():
    win = hyprctl_json("activewindow")
    if not win or not win.get("address"):
        return
    addr = win["address"]
    ws = win["workspace"]
    if ws["name"].startswith("special:"):
        return  # already hidden / scratchpad window
    x, y = win["at"]
    w, h = win["size"]
    # Snapshot while it is still on screen; a hidden window can't be grabbed.
    subprocess.run(
        ["grim", "-g", f"{x},{y} {w}x{h}", "-s", "0.5", thumb_path(addr)],
        capture_output=True,
    )
    meta = {
        "address": addr,
        "class": win.get("class", ""),
        "title": win.get("title", ""),
        "workspace_id": ws["id"],
        "workspace_name": ws["name"],
        "time": time.time(),
    }
    with open(meta_path(addr), "w") as f:
        json.dump(meta, f)
    dispatch(
        "hl.dsp.window.move({ workspace = %s, window = %s, follow = false })"
        % (lua_str(SPECIAL), lua_str("address:" + addr))
    )


def cmd_restore(addr):
    clients = {c["address"]: c for c in minimized_clients()}
    if addr not in clients:
        return
    meta = load_meta(addr)
    ws_id = meta.get("workspace_id")
    if isinstance(ws_id, int) and ws_id > 0:
        target = str(ws_id)
    elif meta.get("workspace_name"):
        target = "name:" + meta["workspace_name"]
    else:
        active = hyprctl_json("activeworkspace") or {}
        target = str(active.get("id", 1))
    dispatch(
        "hl.dsp.window.move({ workspace = %s, window = %s, follow = false })"
        % (lua_str(target), lua_str("address:" + addr))
    )
    dispatch("hl.dsp.focus({ window = %s })" % lua_str("address:" + addr))
    for p in (meta_path(addr), thumb_path(addr)):
        try:
            os.remove(p)
        except OSError:
            pass


def entries():
    """Minimized windows, newest first, with whatever metadata we have."""
    out = []
    for c in minimized_clients():
        addr = c["address"]
        meta = load_meta(addr)
        thumb = thumb_path(addr)
        out.append(
            {
                "address": addr,
                "cls": c.get("class", "") or meta.get("class", ""),
                "title": c.get("title", "") or meta.get("title", ""),
                "workspace": meta.get("workspace_name", "?"),
                "thumb": thumb if os.path.exists(thumb) else "",
                "time": meta.get("time", 0),
            }
        )
    out.sort(key=lambda e: e["time"], reverse=True)
    return out


def cmd_restore_last():
    items = entries()
    if items:
        cmd_restore(items[0]["address"])


def carousel_running():
    try:
        with open(PIDFILE) as f:
            pid = int(f.read().strip())
        os.kill(pid, 0)
        return pid
    except (OSError, ValueError):
        return None


def cmd_show():
    pid = carousel_running()
    if pid:  # pressing the key again closes it
        os.kill(pid, signal.SIGTERM)
        return
    items = entries()
    cleanup({e["address"] for e in items})
    if not items:
        notify("No minimized windows")
        return
    if len(items) == 1:
        cmd_restore(items[0]["address"])
        return
    monitor = next(
        (m for m in (hyprctl_json("monitors") or []) if m.get("focused")), {}
    )
    data = {"monitor": monitor.get("name", ""), "items": items}
    with open(QML_TEMPLATE) as f:
        qml = f.read()
    # ensure_ascii keeps odd window titles from breaking the JS literal
    qml = qml.replace(
        "__CAROUSEL_DATA__", json.dumps(data, ensure_ascii=True)
    )
    qml_file = os.path.join(STATE, "carousel.qml")
    with open(qml_file, "w") as f:
        f.write(qml)
    proc = subprocess.Popen(
        ["quickshell", "-p", qml_file],
        stdout=subprocess.DEVNULL,
        stderr=open(os.path.join(STATE, "carousel.log"), "w"),
        start_new_session=True,
    )
    with open(PIDFILE, "w") as f:
        f.write(str(proc.pid))
    proc.wait()
    try:
        os.remove(PIDFILE)
    except OSError:
        pass


def main():
    os.makedirs(STATE, exist_ok=True)
    args = sys.argv[1:]
    cmd = args[0] if args else "show"
    if cmd == "minimize":
        cmd_minimize()
    elif cmd == "show":
        cmd_show()
    elif cmd == "restore" and len(args) > 1:
        cmd_restore(args[1])
    elif cmd == "restore-last":
        cmd_restore_last()
    elif cmd == "list":
        print(json.dumps(entries(), indent=2))
    else:
        print(__doc__)
        sys.exit(2)


if __name__ == "__main__":
    main()
