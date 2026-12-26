#!/usr/bin/env python3
"""Generate xutil_omarchy_icons.py: 16x16 pixel-grid icons in Omarchy's arcade style.

Each icon is 16 rows of 16 role letters (M, E, K, P, B, D, I, S, C, R, O or '.'
for transparent). At runtime the letters are filled from the active Omarchy theme
(or xutil's current colour theme) using the same roles as Omarchy's
`omarchy-theme-icon-palette`, so the icons follow the theme live.

Where xutil has an exact app match in Omarchy's arcade set, the real pixel art is
extracted from its .svg.tpl; the remaining icons are pixelated from xutil's own
icon set and tinted to the same theme roles.

Usage: python3 tools/make_omarchy_icons.py [omarchy-icons-dir]
       (default: /usr/share/omarchy/icons/arcade; needs rsvg-convert)
"""
import base64
import re
import struct
import subprocess
import sys
import zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
ARCADE = Path(sys.argv[1] if len(sys.argv) > 1 else "/usr/share/omarchy/icons/arcade")
OUT = HERE / "xutil_omarchy_icons.py"

# role letter -> Omarchy template placeholder
ROLES = {
    "M": "icon_main", "E": "icon_main_end", "K": "icon_mark",
    "P": "icon_paper", "B": "icon_body", "D": "icon_edge", "I": "icon_ink",
    "S": "icon_shadow", "C": "icon_contrast", "R": "icon_red", "O": "icon_orange",
}
VAR_FOR_ROLE = {v: k for k, v in ROLES.items()}

# xutil icon key -> Omarchy arcade template (exact app matches only)
FROM_ARCADE = {
    "bitwarden": "bitwarden", "brave": "brave-desktop", "chatgpt": "chatgpt",
    "chromium": "chromium", "claude": "claude-desktop", "cursor": "co.anysphere.cursor",
    "discord": "omarchy-discord", "docker": "docker", "firefox": "firefox",
    "kdenlive": "kdenlive", "libreoffice": "libreoffice-startcenter", "neovim": "nvim",
    "signal": "signal-desktop", "steam": "steam", "vscode": "vscode",
    "whatsapp": "whatsapp", "windows": "windows", "word": "microsoft-word",
    "x": "x", "zed": "zed",
}

# Dominant colour of a classic xutil glyph -> Omarchy role
COLOUR_ROLE = {
    "7AA2F7": "M", "7DCFFF": "M", "BB9AF7": "K", "E0AF68": "O",
    "9ECE6A": "K", "F7768E": "R", "FF9E64": "O", "1A1B26": "S",
}

def make_logo():
    """Hand-drawn 16x16 pixel logo: xutil's >_ mark in a framed dark tile."""
    g = [["."] * 16 for _ in range(16)]
    for y in range(1, 15):
        for x in range(1, 15):
            if x in (1, 14) or y in (1, 14):
                if (x, y) not in ((1, 1), (14, 1), (1, 14), (14, 14)):
                    g[y][x] = "M"
            else:
                g[y][x] = "S"
    for i in range(5):
        for dx, dy in ((0, 0), (1, 0), (0, 1)):
            for x, y in ((4 + i + dx, 4 + i + dy), (4 + i + dx, 12 - i - dy)):
                g[y][x] = "M"
    for x in range(9, 13):
        g[11][x] = "K"
    return ["".join(r) for r in g]


LOGO = make_logo()


def read_rgba_png(data):
    """Decode an 8-bit RGBA PNG (what rsvg-convert emits) without external deps."""
    assert data[:8] == b"\x89PNG\r\n\x1a\n", "not a PNG"
    pos, idat, w = 8, b"", None
    while pos < len(data):
        n = struct.unpack(">I", data[pos:pos + 4])[0]
        kind = data[pos + 4:pos + 8]
        chunk = data[pos + 8:pos + 8 + n]
        pos += 12 + n
        if kind == b"IHDR":
            w, h, depth, colour = struct.unpack(">IIBB", chunk[:10])
            assert depth == 8 and colour == 6, "expected 8-bit RGBA PNG"
        elif kind == b"IDAT":
            idat += chunk
        elif kind == b"IEND":
            break
    raw = zlib.decompress(idat)
    stride = w * 4
    out, prev = [], bytearray(stride)
    i = 0
    for _ in range(h):
        filt = raw[i]
        row = bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        for x in range(stride):
            a = row[x - 4] if x >= 4 else 0
            b = prev[x]
            c = prev[x - 4] if x >= 4 else 0
            if filt == 1:
                row[x] = (row[x] + a) & 255
            elif filt == 2:
                row[x] = (row[x] + b) & 255
            elif filt == 3:
                row[x] = (row[x] + ((a + b) >> 1)) & 255
            elif filt == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                row[x] = (row[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
            elif filt != 0:
                raise ValueError("unsupported PNG filter %d" % filt)
        out.append(row)
        prev = row
    return w, h, out


def render_svg(svg, size):
    png = subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size)],
                         input=svg.encode(), capture_output=True, check=True).stdout
    return read_rgba_png(png)


def arcade_grid(path):
    """Render a .svg.tpl onto the 16x16 pixel grid and map each cell to a role letter."""
    text = path.read_text(encoding="utf-8")
    roles = sorted(set(re.findall(r"\{\{\s*(icon_\w+)\s*\}\}", text)))
    colours = {}
    for i, role in enumerate(roles):
        colours[role] = "#%02x%02x%02x" % (0x10 + i * 0x10, 0, 0)
    svg = text
    for role, col in colours.items():
        svg = svg.replace("{{ " + role + " }}", col).replace("{{" + role + "}}", col)
    # Omarchy's 16x16 grid is 28 units per cell, offset 32 in a 512 viewBox
    # (or offset from translate(dx dy) for the compact 15x15 marks).
    m = re.search(r'transform="translate\((\d+)\s+(\d+)\)\s+scale\(28\)"', svg)
    box = "%s %s 448 448" % (m.group(1), m.group(2)) if m else "32 32 448 448"
    svg = re.sub(r'viewBox="[^"]+"', 'viewBox="%s"' % box, svg, count=1)
    w, h, rows = render_svg(svg, 16)
    assert (w, h) == (16, 16)
    lookup = {tuple(int(colours[r][i:i + 2], 16) for i in (1, 3, 5)): VAR_FOR_ROLE[r] for r in roles}
    grid = []
    for row in rows:
        line = ""
        for x in range(16):
            rgb = tuple(row[x * 4:x * 4 + 3])
            line += lookup.get(rgb, ".")
        grid.append(line)
    return grid


def pixelate(png_bytes, role):
    """Downsample a 64px classic icon to a 12x12 pixel glyph centred on the 16x16 grid."""
    w, h, rows = read_rgba_png(png_bytes)
    cell = w / 12
    glyph = []
    for gy in range(12):
        line = ""
        for gx in range(12):
            total, count = 0, 0
            for y in range(int(gy * cell), max(int(gy * cell) + 1, int((gy + 1) * cell))):
                for x in range(int(gx * cell), max(int(gx * cell) + 1, int((gx + 1) * cell))):
                    total += rows[y][x * 4 + 3] / 255
                    count += 1
            line += role if total / count >= 0.34 else "."
        glyph.append(line)
    grid = ["." * 16, "." * 16]
    for line in glyph:
        grid.append(".." + line + "..")
    grid.extend(["." * 16, "." * 16])
    # A 1-cell shadow down-right gives the layered Omarchy pixel depth.
    shaded = [list(r) for r in grid]
    for y in range(14, -1, -1):
        for x in range(14, -1, -1):
            if grid[y][x] not in (".", "S") and grid[y + 1][x + 1] == ".":
                shaded[y + 1][x + 1] = "S"
    return ["".join(r) for r in shaded]


def main():
    sys.path.insert(0, str(HERE))
    sys.path.insert(0, str(HERE / "dist"))
    from xutil_icons import ICONS  # classic 64px PNGs

    import ast

    def literal(name, path):
        for node in ast.parse(path.read_text(encoding="utf-8")).body:
            if isinstance(node, ast.Assign) and any(getattr(t, "id", "") == name for t in node.targets):
                return ast.literal_eval(node.value)
        return {}

    icon_for = literal("ICON_FOR", HERE / "xutil.py")
    glyphs = literal("GLYPHS", HERE / "tools" / "make_icons.py")
    keys = sorted({k.split(".")[0] for k in ICONS} | set(icon_for.values()))

    grids = {"logo": LOGO}
    used = []
    for key in keys:
        if key in grids:
            continue
        tpl = FROM_ARCADE.get(key)
        if tpl and (ARCADE / (tpl + ".svg.tpl")).exists():
            grids[key] = arcade_grid(ARCADE / (tpl + ".svg.tpl"))
            used.append("arcade:" + tpl)
            continue
        role = COLOUR_ROLE.get(glyphs.get(key, ("", "7AA2F7"))[1], "M")
        grids[key] = pixelate(base64.b64decode(ICONS[key]), role)
        used.append("pixel:" + role)
    # Validate every grid: 16 rows of exactly 16 known letters
    for key, grid in grids.items():
        assert len(grid) == 16 and all(len(r) == 16 and set(r) <= set(ROLES) | {"."} for r in grid), key

    lines = [
        '"""Generated by tools/make_omarchy_icons.py - 16x16 Omarchy-style pixel icons. Do not edit."""',
        "ROLES = " + repr(ROLES),
        "GRIDS = {",
    ]
    for key, grid in sorted(grids.items()):
        lines.append("    %r: (" % key)
        for row in grid:
            lines.append("        %r," % row)
        lines.append("    ),")
    lines.append("}")
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("wrote %s (%d KB, %d icons); arcade templates: %d" %
          (OUT, OUT.stat().st_size // 1024, len(grids), sum(u.startswith("arcade") for u in used)))
    for key in ("logo", "firefox", "folder", "check", "playdark", "windows"):
        print("\n" + key)
        print("\n".join(grids[key]))


if __name__ == "__main__":
    main()
