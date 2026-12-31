#!/usr/bin/env python3
"""Draw Strata's app icon: isometric voxels wearing the game's own tiles.

Reads textures/palette.txt and textures/blocks/*.txt and writes one square, full-bleed SVG per scene
to design/icon/. The CHOSEN scene is then rounded for the Dock and rendered to icon/strata.png and
icon/strata.icns, which project.godot points at. Python's standard library plus macOS's sips and
iconutil, so run it on a Mac and commit what it writes.
"""

from __future__ import annotations

import subprocess
import tempfile
from pathlib import Path

from bake_textures import ROOT, TEXTURE_ROOT, load_grid, load_palette

OUT_DIR = ROOT / "design" / "icon"
APP_DIR = ROOT / "icon"
CHOSEN = "strata"
CANVAS = 512
# Apple's Dock grid, scaled from 1024: an 824px rounded body inside a transparent margin.
MAC_BODY = CANVAS * 824 / 1024
MAC_RADIUS = CANVAS * 185 / 1024
# How far each visible face is darkened: the top catches the sun, the right side is in shade.
SHADE = {"top": 1.0, "left": 0.80, "right": 0.62}
# block -> (top tile, side tile)
TILES = {
    "grass": ("grass_top", "grass_side"),
    "wood": ("wood_top", "wood_side"),
    **{name: (name, name) for name in (
        "dirt", "stone", "cobble", "sand", "leaves", "water",
        "dark_brick", "dark_metal", "portal", "machine")},
}
# Tiles that give off light and so ignore face shading.
GLOWING = {"portal"}

Voxels = dict[tuple[int, int, int], str]


def fill(voxels: Voxels, block: str, xs, ys, zs) -> None:
    for x in xs:
        for y in ys:
            for z in zs:
                voxels[x, y, z] = block


def island() -> Voxels:
    """A cut-out piece of the overworld: the layers, a tree, a pond and a lit portal."""
    v: Voxels = {}
    size = range(7)
    fill(v, "stone", size, range(0, 2), size)
    fill(v, "dirt", size, range(2, 3), size)
    fill(v, "grass", size, range(3, 4), size)
    # Pond in the near-right corner, with a sandy shore.
    fill(v, "sand", range(3, 7), [3], range(3, 7))
    fill(v, "water", range(4, 7), [3], range(4, 7))
    # A rise at the back.
    fill(v, "grass", range(0, 3), [4], range(0, 2))
    fill(v, "dirt", range(0, 3), [3], range(0, 2))
    # Tree.
    fill(v, "wood", [1], range(5, 7), [1])
    fill(v, "leaves", range(0, 3), range(7, 9), range(0, 3))
    fill(v, "leaves", [1], [9], [1])
    # Portal frame standing near the left edge, facing the viewer.
    fill(v, "dark_brick", range(1, 5), range(4, 9), [5])
    for x in (1, 4):
        for y in (4, 8):
            v[x, y, 5] = "dark_metal"
    fill(v, "portal", range(2, 4), range(5, 8), [5])
    return v


def strata() -> Voxels:
    """One chunk, sliced to show its layers. The name, drawn."""
    v: Voxels = {}
    size = range(4)
    for y, block in enumerate(["dark_brick", "stone", "dirt", "grass"]):
        fill(v, block, size, [y], size)
    # A step cut from the near corner so it reads as blocks and not a box.
    del v[3, 3, 3], v[2, 3, 3], v[3, 3, 2]
    fill(v, "wood", [1], range(4, 6), [1])
    fill(v, "leaves", range(0, 3), [6], range(0, 3))
    fill(v, "leaves", [1], [7], [1])
    return v


def portal() -> Voxels:
    """The doorway to the dark dimension."""
    v: Voxels = {}
    fill(v, "stone", range(6), [0], range(4))
    fill(v, "dark_brick", range(6), [0], range(1, 3))
    fill(v, "dark_brick", range(1, 5), range(1, 6), [1])
    for x in (1, 4):
        for y in (1, 5):
            v[x, y, 1] = "dark_metal"
    fill(v, "portal", range(2, 4), range(2, 5), [1])
    return v


SKIES = {
    "day": ["#5b86d6", "#6c97e0", "#7ea9ea", "#93bcf2", "#aed2f8"],
    "night": ["#100d18", "#161121", "#1d152c", "#261a39", "#301f49"],
}
# name -> (voxels, sky, share of the canvas the drawing may fill)
SCENES = {
    "island": (island, "day", 0.86),
    "strata": (strata, "day", 0.78),
    "portal": (portal, "night", 0.82),
}


def shade(colour: tuple[int, int, int], factor: float) -> str:
    return "#" + "".join(f"{round(c * factor):02x}" for c in colour)


def faces(voxels: Voxels):
    """Visible faces in back-to-front order as (block, side, origin, u, v) in voxel space."""
    for x, y, z in sorted(voxels, key=lambda p: (sum(p), p[1])):
        block = voxels[x, y, z]
        if (x, y + 1, z) not in voxels:
            yield block, "top", (x, y + 1, z), (1, 0, 0), (0, 0, 1)
        if (x, y, z + 1) not in voxels:
            yield block, "left", (x, y + 1, z + 1), (1, 0, 0), (0, -1, 0)
        if (x + 1, y, z) not in voxels:
            yield block, "right", (x + 1, y + 1, z + 1), (0, 0, -1), (0, -1, 0)


def project(point) -> tuple[float, float]:
    x, y, z = point
    return (x - z), (x + z) * 0.5 - y


def render(voxels: Voxels, sky: str, coverage: float, palette) -> str:
    grids = {name: load_grid(TEXTURE_ROOT / "blocks" / f"{name}.txt")
             for pair in TILES.values() for name in pair}
    drawn = list(faces(voxels))
    corners = [project(tuple(o[i] + a * u[i] + b * v[i] for i in range(3)))
               for _, _, o, u, v in drawn for a in (0, 1) for b in (0, 1)]
    xs, ys = zip(*corners)
    scale = CANVAS * coverage / max(max(xs) - min(xs), max(ys) - min(ys))
    dx = CANVAS / 2 - scale * (max(xs) + min(xs)) / 2
    dy = CANVAS / 2 - scale * (max(ys) + min(ys)) / 2

    def quad(o, u, v, a0, b0, a1, b1) -> str:
        points = []
        for a, b in ((a0, b0), (a1, b0), (a1, b1), (a0, b1)):
            px, py = project(tuple(o[i] + a * u[i] + b * v[i] for i in range(3)))
            points.append(f"{px * scale + dx:.1f},{py * scale + dy:.1f}")
        return " ".join(points)

    out = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {CANVAS} {CANVAS}" '
           f'width="{CANVAS}" height="{CANVAS}">',
           "<title>Strata</title>",
           "<!-- Written by tools/make_icon.py from the game's tiles. Edit the script, not this. -->"]
    bands = SKIES[sky]
    height = CANVAS / len(bands)
    for i, colour in enumerate(bands):
        out.append(f'<rect y="{i * height:.1f}" width="{CANVAS}" height="{height + 1:.1f}" fill="{colour}"/>')
    for block, side, o, u, v in drawn:
        grid = grids[TILES[block][0 if side == "top" else 1]]
        factor = 1.0 if block in GLOWING else SHADE[side]
        flat = "".join(grid)
        base = max(set(flat), key=flat.count)
        fill_colour = shade(palette[base], factor)
        # A hairline stroke closes the antialiasing gaps between neighbouring faces.
        out.append(f'<polygon points="{quad(o, u, v, 0, 0, 1, 1)}" fill="{fill_colour}" '
                   f'stroke="{fill_colour}" stroke-width="0.7"/>')
        for row, line in enumerate(grid):
            for col, char in enumerate(line):
                if char != base:
                    cell = quad(o, u, v, col / 16, row / 16, (col + 1) / 16, (row + 1) / 16)
                    out.append(f'<polygon points="{cell}" fill="{shade(palette[char], factor)}"/>')
    out.append("</svg>")
    return "\n".join(out) + "\n"


def mac_frame(svg: str) -> str:
    """The same art, shrunk and corner-rounded the way macOS expects an app icon to arrive."""
    start = svg.index(">") + 1
    inner = svg[start:svg.rindex("</svg>")]
    margin = (CANVAS - MAC_BODY) / 2
    return (
        f'{svg[:start]}\n<defs><clipPath id="dock"><rect x="{margin}" y="{margin}" width="{MAC_BODY}" '
        f'height="{MAC_BODY}" rx="{MAC_RADIUS}"/></clipPath></defs>\n'
        f'<g clip-path="url(#dock)"><g transform="translate({margin} {margin}) scale({MAC_BODY / CANVAS})">'
        f"{inner}</g></g>\n</svg>\n"
    )


def sips(*args: object) -> None:
    subprocess.run(["sips", *map(str, args)], check=True, stdout=subprocess.DEVNULL)


def export(svg: str) -> None:
    """Rasterise the Dock art into the PNG and the .icns the project loads."""
    APP_DIR.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory() as work:
        source = Path(work) / "dock.svg"
        # Rasterise at 1024 so the Retina sizes are drawn, not upscaled.
        source.write_text(svg.replace(f'width="{CANVAS}" height="{CANVAS}">', 'width="1024" height="1024">', 1),
                          encoding="utf-8")
        big = Path(work) / "1024.png"
        sips("-s", "format", "png", source, "--out", big)
        iconset = Path(work) / "strata.iconset"
        iconset.mkdir()
        for points in (16, 32, 128, 256, 512):
            for factor in (1, 2):
                suffix = "@2x" if factor == 2 else ""
                sips("-z", points * factor, points * factor, big,
                     "--out", iconset / f"icon_{points}x{points}{suffix}.png")
        sips("-z", 512, 512, big, "--out", APP_DIR / "strata.png")
        subprocess.run(["iconutil", "-c", "icns", iconset, "-o", APP_DIR / "strata.icns"], check=True)


def main() -> None:
    palette = load_palette(TEXTURE_ROOT / "palette.txt")
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, (scene, sky, coverage) in SCENES.items():
        (OUT_DIR / f"{name}.svg").write_text(render(scene(), sky, coverage, palette), encoding="utf-8")
        print(f"make_icon: {name}.svg")
    export(mac_frame((OUT_DIR / f"{CHOSEN}.svg").read_text(encoding="utf-8")))
    print(f"make_icon: icon/strata.png and icon/strata.icns from {CHOSEN}")


if __name__ == "__main__":
    main()
