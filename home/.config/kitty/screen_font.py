# Run by kitty while it reads kitty.conf (geninclude, at the end of kitty.conf): a bigger font for terminals on the
# screens listed in $XDG_RUNTIME_DIR/kitty-screen-font (written at login by ~/.local/bin/kitty-screen-font from
# host.lua's KITTY_FONT_BY_SCREEN, e.g. "eDP-1=13"). On any other screen it prints nothing, so kitty.conf's font_size
# stays. It asks Hyprland which screen this kitty's window is on; when the window moves to a screen with another size,
# kitty-screen-font makes kitty reload its config (SIGUSR1), which runs this again.
import json
import os
import subprocess


def hypr(what):
    out = subprocess.run(["hyprctl", what, "-j"], capture_output=True, text=True, timeout=2).stdout
    return json.loads(out)


def wanted_size():
    runtime = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    try:
        with open(os.path.join(runtime, "kitty-screen-font")) as f:
            sizes = dict(pair.split("=", 1) for pair in f.read().split() if "=" in pair)
        screens = {m["id"]: m["name"] for m in hypr("monitors")}
        mine = {os.getpid(), os.getppid()}   # kitty itself, or its helper process running this script
        for window in hypr("clients"):
            if window.get("pid") in mine and window.get("mapped"):
                return sizes.get(screens.get(window.get("monitor")))
    except Exception:
        return None
    return None


size = wanted_size()
if size:
    print(f"font_size {size}")
