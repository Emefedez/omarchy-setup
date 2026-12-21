#!/usr/bin/env python3
"""Check the hotkeys in a Hyprland bindings.lua (Omarchy's Lua config).

    lib/hotkeys_check.py ~/.config/hypr/bindings.lua      → TSV: status, keys, action, note

For every o.bind / hl.bind it checks what can be checked without pressing the key:
  * shell commands it runs exist (first word on PATH, or the path it names)
  * Hyprland dispatchers it uses (hl.dsp.window.kill, ...) exist in the installed Hyprland
    (from its Lua stubs, /usr/share/hypr/stubs/hl.meta.lua)
  * omarchy-shell targets that are plugins are installed
Status: ok | warn | error. Exit 1 if anything is an error.
"""
import os
import re
import shutil
import sys

STUBS = "/usr/share/hypr/stubs/hl.meta.lua"
HOME = os.path.expanduser("~")


def dispatchers():
    """{'window.kill', 'focus', 'workspace.toggle_special', ...} from the Lua stubs."""
    try:
        text = open(STUBS).read()
    except OSError:
        return None
    found = set()
    for cls, body in re.findall(r"---@class HL\.Dsp(\w*)Namespace\n((?:---@field[^\n]*\n)+)", text):
        ns = cls.lower()
        for field, kind in re.findall(r"---@field (\w+) (\S+)", body):
            if kind.startswith("fun"):
                found.add(f"{ns}.{field}" if ns else field)
    return found


def split_args(s):
    """Top-level comma split of a Lua call's argument list."""
    out, depth, cur, quote = [], 0, "", None
    for ch in s:
        if quote:
            cur += ch
            if ch == quote:
                quote = None
            continue
        if ch in "\"'":
            quote = ch
        elif ch in "({[":
            depth += 1
        elif ch in ")}]":
            depth -= 1
        if ch == "," and depth == 0:
            out.append(cur.strip())
            cur = ""
        else:
            cur += ch
    if cur.strip():
        out.append(cur.strip())
    return out


def lua_string(expr):
    """Evaluate simple Lua string expressions: "a", os.getenv("HOME") .. "/b", local names are unknown."""
    parts = [p.strip() for p in expr.split("..")]
    out = ""
    for p in parts:
        m = re.fullmatch(r'"((?:[^"\\]|\\.)*)"', p)
        if m:
            out += m.group(1)
        elif re.fullmatch(r'os\.getenv\("HOME"\)', p):
            out += HOME
        else:
            return None
    return out


def calls(text):
    """Yield (kind, args) for o.bind(...) and hl.bind(...) calls, joined across lines."""
    for m in re.finditer(r"^\s*(o|hl)\.bind\(", text, re.M):
        i, depth = m.end(), 1
        while i < len(text) and depth:
            depth += {"(": 1, ")": -1}.get(text[i], 0)
            i += 1
        yield m.group(1), split_args(text[m.end():i - 1])


def check_command(cmd, locals_):
    cmd = cmd.replace("$HOME", HOME)
    word = cmd.split()[0] if cmd.split() else ""
    if not word:
        return "warn", "empty command"
    if word in ("python3", "bash", "sh") and len(cmd.split()) > 1:
        target = cmd.split()[1]
        return ("ok", "") if os.path.exists(target) else ("error", f"missing {target}")
    if word.startswith("/"):
        return ("ok", "") if os.access(word, os.X_OK) else ("error", f"missing {word}")
    if not shutil.which(word):
        return "error", f"command not found: {word}"
    m = re.match(r"omarchy-shell(?: shell toggle)? ([\w.-]+)", cmd)
    if m and not m.group(1).startswith("omarchy.") and "." in m.group(1):
        if not os.path.isdir(f"{HOME}/.config/omarchy/plugins/{m.group(1)}"):
            return "error", f"plugin {m.group(1)} not installed"
    return "ok", ""


def main(path):
    text = open(path).read()
    # local name = "..." definitions (bindings.lua builds some commands from locals).
    locals_ = {}
    for name, expr in re.findall(r"^\s*local (\w+) = (.+)$", text, re.M):
        val = lua_string(expr.strip())
        if val is not None:
            locals_[name] = val
    known = dispatchers()
    worst = 0
    for kind, args in calls(text):
        if not args:
            continue
        keys = lua_string(args[0]) or args[0]
        desc = lua_string(args[1]) if kind == "o" and len(args) > 1 else None
        action = args[2] if kind == "o" and len(args) > 2 else (args[1] if len(args) > 1 else "")
        status, note = "ok", ""
        dsp = re.findall(r"hl\.dsp\.([\w.]+)\(", action)
        if dsp:
            if known is None:
                status, note = "warn", "Hyprland stubs not found; dispatcher not checked"
            else:
                missing = [d for d in dsp if d not in known]
                if missing:
                    status, note = "error", "not in this Hyprland: hl.dsp." + ", hl.dsp.".join(missing)
            m = re.search(r"hl\.dsp\.exec_cmd\((.*)\)\s*$", action, re.S)
            if status == "ok" and m:
                cmd = lua_string(m.group(1).strip())
                if cmd is not None:
                    status, note = check_command(cmd, locals_)
        elif action.startswith("{"):
            note = "Omarchy action"
        else:
            # A string, or a local + string concatenation.
            expr = action
            for name, val in locals_.items():
                expr = re.sub(rf"\b{name}\b", '"' + val.replace('"', '\\"') + '"', expr)
            cmd = lua_string(expr)
            if cmd is None:
                status, note = "warn", "computed in Lua; not checked"
            else:
                status, note = check_command(cmd, locals_)
        label = desc or (re.search(r'global\("([^"]+)"\)', action).group(1) if "global(" in action else action[:50])
        keys = keys.replace("code:49", "º (left of 1)").replace("masculine", "º (left of 1)")
        print(f"{status}\t{keys}\t{label}\t{note}")
        worst = max(worst, {"ok": 0, "warn": 0, "error": 1}[status])
    return worst


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else f"{HOME}/.config/hypr/bindings.lua"))
