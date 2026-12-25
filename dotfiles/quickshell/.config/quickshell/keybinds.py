#!/usr/bin/env python3
# Reads the Hyprland Lua config and prints its keybinds as JSON for Keybinds.qml.
# Runs every time the cheat sheet opens, so new hl.bind(...) lines show up on their own.
#
# Description for each bind, first match wins:
#   1. a "-- desc: Text" comment at the end of the bind line, or on the line above it
#   2. hl.bind(..., { description = "Text" })
#   3. worked out from the dispatcher (exec_cmd, window.close, focus, ...)
#
# Usage: keybinds.py [config.lua ...]   (default: every *.lua in ~/.config/hypr)
import glob
import json
import os
import re
import sys

HOME = os.path.expanduser("~")

STR = r'"((?:[^"\\]|\\.)*)"|\'((?:[^\'\\]|\\.)*)\''
LOCAL_STR = re.compile(r'^\s*local\s+(\w+)\s*=\s*(?:' + STR + r')')
LOCAL_FN = re.compile(r'^\s*local\s+function\s+(\w+)|^\s*local\s+(\w+)\s*=\s*function')
FOR_LOOP = re.compile(r'^\s*for\s+\w+\s*=')
DESC = re.compile(r'--\s*desc:\s*(.+?)\s*$')

KEY_NAMES = {
    "mouse:272": "LMB drag", "mouse:273": "RMB drag", "mouse:274": "MMB",
    "mouse_down": "Scroll down", "mouse_up": "Scroll up",
    "left": "←", "right": "→", "up": "↑", "down": "↓",
    "return": "Enter", "space": "Space", "slash": "/", "escape": "Esc",
    "XF86AudioRaiseVolume": "Vol +", "XF86AudioLowerVolume": "Vol −",
    "XF86AudioMute": "Mute", "XF86AudioMicMute": "Mic mute",
    "XF86MonBrightnessUp": "Bright +", "XF86MonBrightnessDown": "Bright −",
    "XF86AudioNext": "Next", "XF86AudioPrev": "Prev",
    "XF86AudioPlay": "Play", "XF86AudioPause": "Pause",
}

# Friendly names for commands that are run with exec_cmd
COMMANDS = [
    (r"qs ipc call launcher", "Open app launcher"),
    (r"qs ipc call notes", "Toggle notepad"),
    (r"qs ipc call keybinds", "Show this keybind list"),
    (r"qs ipc call calendar newEvent", "New calendar event"),
    (r"qs ipc call (\w+) toggle(\w*)", lambda m: "Toggle " + m.group(1) + (" " + m.group(2).lower() if m.group(2) else "")),
    (r"hyprlock", "Lock screen"),
    (r"hyprshutdown|dsp\.exit", "Exit Hyprland"),
    (r"set-volume.*%\+", "Volume up"),
    (r"set-volume.*%-", "Volume down"),
    (r"set-mute @DEFAULT_AUDIO_SINK@", "Mute speakers"),
    (r"set-mute @DEFAULT_AUDIO_SOURCE@", "Mute microphone"),
    (r"brightnessctl.*\+", "Brightness up"),
    (r"brightnessctl.*-", "Brightness down"),
    (r"playerctl next", "Next track"),
    (r"playerctl previous", "Previous track"),
    (r"playerctl play-pause", "Play / pause"),
]


def unquote(m):
    return m.group(1) if m.group(1) is not None else m.group(2)


def split_args(s):
    """Split the inside of hl.bind( ... ) on top-level commas."""
    out, depth, cur, quote = [], 0, "", None
    for i, c in enumerate(s):
        if quote:
            cur += c
            if c == quote and s[i - 1] != "\\":
                quote = None
            continue
        if c in "\"'":
            quote = c
        elif c in "({[":
            depth += 1
        elif c in ")}]":
            depth -= 1
            if depth < 0:
                break
        elif c == "," and depth == 0:
            out.append(cur.strip())
            cur = ""
            continue
        cur += c
    if cur.strip():
        out.append(cur.strip())
    return out


def call_args(line, start):
    """Text between the '(' at `start` and its matching ')' (or end of line)."""
    depth, quote = 0, None
    for i in range(start, len(line)):
        c = line[i]
        if quote:
            if c == quote and line[i - 1] != "\\":
                quote = None
        elif c in "\"'":
            quote = c
        elif c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth == 0:
                return line[start + 1:i]
        elif c == "-" and line[i:i + 2] == "--":
            break
    return line[start + 1:]


def eval_str(expr, vars_, in_loop):
    """Evaluate a Lua string expression like  mainMod .. " + SHIFT + " .. key."""
    parts = []
    for p in re.split(r"\s*\.\.\s*", expr.strip()):
        m = re.fullmatch(STR, p)
        if m:
            parts.append(unquote(m))
        elif p in vars_:
            parts.append(vars_[p])
        elif in_loop:
            parts.append("[0-9]")          # loop counter, e.g. the workspace number
        else:
            parts.append(p.upper())
    return "".join(parts)


def pretty_keys(combo):
    keys = [k.strip() for k in combo.split("+") if k.strip()]
    return [KEY_NAMES.get(k, KEY_NAMES.get(k.lower(), k.upper() if len(k) == 1 else k)) for k in keys]


def describe(action, vars_, fn_comments):
    a = action.strip()
    m = re.match(r"hl\.dsp\.exec_cmd\((.*)\)\s*$", a, re.S)
    if m:
        cmd = eval_str(m.group(1), vars_, False)
        for pat, name in COMMANDS:
            hit = re.search(pat, cmd)
            if hit:
                return (name(hit) if callable(name) else name), cmd
        var = m.group(1).strip()
        if var in vars_:   # exec_cmd(terminal) -> "Open terminal (foot)"
            words = re.sub(r"(?<=[a-z])(?=[A-Z])", " ", var).lower()
            return f"Open {words} ({cmd.split()[0]})", cmd
        return "Run " + cmd.split()[0], cmd
    if a.startswith("function"):
        return fn_comments or "Custom Lua function", ""

    def opt(name):
        mm = re.search(name + r"\s*=\s*(?:" + STR + r"|([\w.+-]+))", a)
        if not mm:
            return None
        return mm.group(1) if mm.group(1) is not None else (mm.group(2) if mm.group(2) is not None else mm.group(3))

    if "window.close" in a: return "Close window", ""
    if "window.float" in a: return "Toggle floating", ""
    if "window.pseudo" in a: return "Toggle pseudo-tiling", ""
    if "window.fullscreen" in a: return "Toggle fullscreen", ""
    if "window.drag" in a: return "Move window", ""
    if "window.resize" in a: return "Resize window", ""
    if "togglesplit" in a: return "Toggle split direction", ""
    if "toggle_special" in a: return "Toggle scratchpad", ""
    if "window.move" in a:
        ws = opt("workspace") or "?"
        if ws.startswith("special"): return "Send window to scratchpad", ""
        if ws == "i": return "Send window to workspace [0-9]", ""
        return "Send window to workspace " + ws, ""
    if "dsp.focus" in a:
        d = opt("direction")
        if d: return "Focus window " + d, ""
        ws = opt("workspace")
        if ws == "i": return "Go to workspace [0-9]", ""
        if ws == "e+1": return "Next workspace", ""
        if ws == "e-1": return "Previous workspace", ""
        if ws: return "Go to workspace " + ws, ""
    m = re.match(r"hl\.dsp\.([\w.]+)", a)
    return (m.group(1).replace(".", " ").replace("_", " ").capitalize() if m else a), ""


def category(desc, keys, opts):
    k = " ".join(keys)
    if "mouse = true" in opts or "LMB" in k or "RMB" in k or "Scroll" in k: return "MOUSE"
    if any(w in desc for w in ("Volume", "Mute", "Brightness", "track", "Play")): return "MEDIA"
    if "workspace" in desc.lower() or "scratchpad" in desc: return "WORKSPACES"
    if any(w in desc for w in ("window", "Focus", "floating", "split", "pseudo", "fullscreen", "Minimize")): return "WINDOWS"
    if any(w in desc for w in ("Lock", "Exit", "keybind")): return "SYSTEM"
    return "APPS"


def parse(path):
    try:
        with open(path, encoding="utf-8") as f:
            lines = f.read().split("\n")
    except OSError:
        return []
    vars_, binds = {}, []
    loop_indent = None          # indent of the `for` we're inside, if any
    prev_comment = ""
    src = path.replace(HOME, "~")

    for n, raw in enumerate(lines, 1):
        line = raw.rstrip()
        code = line.lstrip()

        if code.startswith("--"):
            prev_comment = code.lstrip("- ").strip()
            continue

        m = LOCAL_STR.match(line)
        if m:
            vars_[m.group(1)] = m.group(2) if m.group(2) is not None else m.group(3)
        indent = len(line) - len(code)
        if loop_indent is None and FOR_LOOP.match(line):
            loop_indent = indent
        elif loop_indent is not None and re.match(r"end\b", code) and indent == loop_indent:
            loop_indent = None

        i = line.find("hl.bind(")
        if i >= 0 and not code.startswith("--"):
            args = split_args(call_args(line, i + len("hl.bind")))
            if args:
                combo = eval_str(args[0], vars_, loop_indent is not None)
                action = args[1] if len(args) > 1 else ""
                opts = args[2] if len(args) > 2 else ""
                keys = pretty_keys(combo)

                dm = DESC.search(line) or DESC.search("-- " + prev_comment if prev_comment.startswith("desc:") else "")
                od = re.search(r"description\s*=\s*(?:" + STR + ")", opts)
                fn_hint = prev_comment if action.startswith("function") else ""
                if action.startswith("function") and "hl.get_active_window" in "\n".join(lines[n:n + 3]):
                    body = "\n".join(lines[n:n + 3])
                    if "minimize" in body.lower(): fn_hint = "Minimize window"
                desc, cmd = describe(action, vars_, fn_hint)
                if od: desc = unquote(od)
                if dm: desc = dm.group(1)

                flags = [f for f in ("locked", "repeating", "release") if re.search(f + r"\s*=\s*true", opts)]
                binds.append({
                    "keys": keys,
                    "desc": desc,
                    "cmd": cmd,
                    "cat": category(desc, keys, opts),
                    "flags": flags,
                    "src": f"{src}:{n}",
                })
        prev_comment = ""

    # Touchpad gestures: hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
    text = "\n".join(lines)
    for g in re.finditer(r"hl\.gesture\(\{(.*?)\}\)", text, re.S):
        body = g.group(1)
        get = lambda k: (re.search(k + r"\s*=\s*\"?([\w-]+)", body) or [None, "?"])[1]
        n = text[:g.start()].count("\n") + 1
        binds.append({
            "keys": [get("fingers") + "-finger swipe", get("direction")],
            "desc": "Gesture: " + get("action"),
            "cmd": "", "cat": "GESTURES", "flags": [], "src": f"{src}:{n}",
        })
    return binds


def main():
    files = sys.argv[1:] or sorted(glob.glob(os.path.join(HOME, ".config/hypr/*.lua")))
    out = []
    for f in files:
        out.extend(parse(f))
    print(json.dumps(out))


if __name__ == "__main__":
    main()
