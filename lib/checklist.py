#!/usr/bin/env python3
"""Checklist for setup.sh: Space toggles, Enter confirms, Esc cancels.

Input on stdin, one item per line, tab-separated:   id <TAB> label <TAB> 0|1 [<TAB> group]
Output on stdout: the ids that are ticked, one per line (exit 0); Esc/q prints nothing (exit 1).

    printf 'a\tFirst\t1\tBase\nb\tSecond\t0\tTools\n' | lib/checklist.py --header "Pick"

Keys: ↑/↓ j/k move · PgUp/PgDn · Home/End · Space toggle · a all · n none · Enter done · Esc/q back
"""
import argparse
import curses
import os
import sys


def run(stdscr, items, header, footer):
    curses.curs_set(0)
    curses.use_default_colors()
    for n, fg in enumerate((curses.COLOR_GREEN, curses.COLOR_YELLOW, curses.COLOR_BLUE, curses.COLOR_WHITE), 1):
        curses.init_pair(n, fg, -1)
    GREEN, YELLOW, BLUE, DIM = (curses.color_pair(i) for i in (1, 2, 3, 4))
    # Rows: group headings are not selectable.
    rows, last_group = [], None
    for i, it in enumerate(items):
        if it["group"] and it["group"] != last_group:
            rows.append(("group", it["group"]))
            last_group = it["group"]
        rows.append(("item", i))
    selectable = [r for r, (kind, _) in enumerate(rows) if kind == "item"]
    cur, top = 0, 0
    while True:
        h, w = stdscr.getmaxyx()
        body = max(3, h - 4)
        row = selectable[cur]
        if row < top:
            top = row
        if row >= top + body:
            top = row - body + 1
        if cur == 0:
            top = 0
        stdscr.erase()
        stdscr.addnstr(0, 0, header, w - 1, BLUE | curses.A_BOLD)
        for y, (kind, val) in enumerate(rows[top:top + body], start=1):
            if kind == "group":
                stdscr.addnstr(y, 0, f"── {val} " + "─" * max(0, w - len(val) - 5), w - 1, BLUE)
                continue
            it = items[val]
            mine = top + y - 1 == row
            box = "[x]" if it["on"] else "[ ]"
            stdscr.addnstr(y, 0, "›" if mine else " ", 1, YELLOW | curses.A_BOLD)
            stdscr.addnstr(y, 2, box, 3, (GREEN | curses.A_BOLD) if it["on"] else DIM)
            attr = (YELLOW | curses.A_BOLD) if mine else (GREEN if it["on"] else curses.A_NORMAL)
            stdscr.addnstr(y, 6, it["label"], max(0, w - 7), attr)
        ticked = sum(it["on"] for it in items)
        stdscr.addnstr(h - 2, 0, f"{ticked} of {len(items)} selected", w - 1, DIM)
        stdscr.addnstr(h - 1, 0, footer, w - 1, DIM)
        stdscr.refresh()
        k = stdscr.getch()
        if k in (curses.KEY_UP, ord("k")):
            cur = max(0, cur - 1)
        elif k in (curses.KEY_DOWN, ord("j")):
            cur = min(len(selectable) - 1, cur + 1)
        elif k == curses.KEY_PPAGE:
            cur = max(0, cur - body)
        elif k == curses.KEY_NPAGE:
            cur = min(len(selectable) - 1, cur + body)
        elif k == curses.KEY_HOME:
            cur = 0
        elif k == curses.KEY_END:
            cur = len(selectable) - 1
        elif k == ord(" "):
            it = items[rows[selectable[cur]][1]]
            it["on"] = not it["on"]
        elif k == ord("a"):
            for it in items:
                it["on"] = True
        elif k == ord("n"):
            for it in items:
                it["on"] = False
        elif k in (curses.KEY_ENTER, 10, 13):
            return [it["id"] for it in items if it["on"]]
        elif k in (27, ord("q")):
            return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--header", default="Choose")
    ap.add_argument("--footer", default="Space toggle · a all · n none · Enter done · Esc back")
    args = ap.parse_args()
    items = []
    for line in sys.stdin.read().splitlines():
        parts = line.split("\t")
        if len(parts) < 3:
            continue
        items.append({"id": parts[0], "label": parts[1], "on": parts[2] == "1", "group": parts[3] if len(parts) > 3 else ""})
    if not items:
        return 1
    os.environ.setdefault("ESCDELAY", "25")
    # stdin was the item list: read keys from the terminal instead.
    # stdout is captured by the caller: draw on the terminal, keep the real stdout for the result.
    result_fd = os.dup(1)
    tty_in, tty_out = open("/dev/tty"), open("/dev/tty", "w")
    os.dup2(tty_in.fileno(), 0)
    os.dup2(tty_out.fileno(), 1)
    result = curses.wrapper(run, items, args.header, args.footer)
    if result is None:
        return 1
    os.write(result_fd, "".join(i + "\n" for i in result).encode())
    return 0


if __name__ == "__main__":
    sys.exit(main())
