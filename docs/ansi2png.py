#!/usr/bin/env python3
"""Render a `tmux capture-pane -e` dump (ANSI colors) to a PNG, Tokyo Night palette.

    tmux capture-pane -p -e -t SESSION > shot.ans
    python3 docs/ansi2png.py shot.ans docs/screenshots/menu.png

Used to make the README screenshots from the real TUI without opening any window.
"""
import re
import sys

from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Regular.ttf"
FALLBACK = "/usr/share/fonts/Adwaita/AdwaitaSans-Regular.ttf"  # glyphs JetBrains Mono lacks (★)
BOLD = "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Bold.ttf"
SIZE = 22
BG = (26, 27, 38)
FG = (192, 202, 245)
# Tokyo Night terminal colors 0-15
PALETTE = [(21, 22, 30), (247, 118, 142), (158, 206, 106), (224, 175, 104), (122, 162, 247), (187, 154, 247),
           (125, 207, 255), (169, 177, 214), (65, 72, 104), (247, 118, 142), (158, 206, 106), (224, 175, 104),
           (122, 162, 247), (187, 154, 247), (125, 207, 255), (192, 202, 245)]


def xterm256(n):
    if n < 16:
        return PALETTE[n]
    if n < 232:
        n -= 16
        steps = [0, 95, 135, 175, 215, 255]
        return steps[n // 36], steps[(n // 6) % 6], steps[n % 6]
    v = 8 + (n - 232) * 10
    return v, v, v


SGR = re.compile(r"\x1b\[([0-9;]*)m")


def parse(line):
    """Yield (text, fg, bg, bold, faint) runs."""
    fg, bg, bold, faint = FG, None, False, False
    pos = 0
    for m in SGR.finditer(line):
        if m.start() > pos:
            yield line[pos:m.start()], fg, bg, bold, faint
        codes = [int(c) if c else 0 for c in m.group(1).split(";")] or [0]
        i = 0
        while i < len(codes):
            c = codes[i]
            if c == 0:
                fg, bg, bold, faint = FG, None, False, False
            elif c == 1:
                bold = True
            elif c == 2:
                faint = True
            elif c == 22:
                bold = faint = False
            elif 30 <= c <= 37:
                fg = PALETTE[c - 30]
            elif 90 <= c <= 97:
                fg = PALETTE[c - 90 + 8]
            elif c == 39:
                fg = FG
            elif 40 <= c <= 47:
                bg = PALETTE[c - 40]
            elif c == 49:
                bg = None
            elif c in (38, 48) and i + 1 < len(codes):
                if codes[i + 1] == 5 and i + 2 < len(codes):
                    col = xterm256(codes[i + 2]); i += 2
                elif codes[i + 1] == 2 and i + 4 < len(codes):
                    col = tuple(codes[i + 2:i + 5]); i += 4
                else:
                    col = FG
                if c == 38:
                    fg = col
                else:
                    bg = None if col in ((28, 28, 28), xterm256(234)) else col
            i += 1
        pos = m.end()
    if pos < len(line):
        yield line[pos:], fg, bg, bold, faint


def expand_tabs(line):
    """Tabs to spaces by visible column (ANSI codes take no width)."""
    out, col, pos = [], 0, 0
    for m in re.finditer(r"\x1b\[[0-9;]*m|\t|[^\x1b\t]+", line):
        s = m.group(0)
        if s == "\t":
            n = 8 - col % 8
            out.append(" " * n); col += n
        elif s.startswith("\x1b"):
            out.append(s)
        else:
            out.append(s); col += len(s)
    return "".join(out)


def main(src, dest, trim=True):
    lines = [expand_tabs(l) for l in open(src, encoding="utf-8", errors="replace").read().rstrip("\n").split("\n")]
    if trim:
        while lines and not SGR.sub("", lines[-1]).strip():
            lines.pop()
    font, bold_font = ImageFont.truetype(FONT, SIZE), ImageFont.truetype(BOLD, SIZE)
    try:
        fallback = ImageFont.truetype(FALLBACK, SIZE)
    except OSError:
        fallback = font
    try:  # characters the main font has no glyph for go to the fallback font
        from fontTools.ttLib import TTFont
        cmap = TTFont(FONT).getBestCmap()
        missing = {c for l in lines for c in SGR.sub("", l) if ord(c) not in cmap}
    except ImportError:
        missing = {"★"}
    cw = font.getbbox("M")[2]
    ch = int(SIZE * 1.35)
    cols = max(len(SGR.sub("", l)) for l in lines)
    pad = 28
    img = Image.new("RGB", (cols * cw + 2 * pad, len(lines) * ch + 2 * pad), BG)
    draw = ImageDraw.Draw(img)
    for row, line in enumerate(lines):
        x = pad
        y = pad + row * ch
        for text, fg, bg, bold, faint in parse(line):
            w = len(text) * cw
            if bg:
                draw.rectangle([x, y, x + w, y + ch], fill=bg)
            if faint:
                fg = tuple((a + b) // 2 for a, b in zip(fg, BG))
            for k, chr_ in enumerate(text):
                f = fallback if chr_ in missing else (bold_font if bold else font)
                draw.text((x + k * cw, y + 3), chr_, font=f, fill=fg)
            x += w
    img.save(dest)
    print(f"{dest}: {img.size[0]}x{img.size[1]}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
