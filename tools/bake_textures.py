#!/usr/bin/env python3
"""Bake Strata's text-grid block textures to PNG.

Each texture is a 16x16 grid of palette characters in textures/<group>/<name>.txt.
The palette lives in textures/palette.txt. The tool writes 16x16 RGBA PNGs to
textures/baked/<name>.png using only the Python standard library, so a tile is
reviewable in a diff and regenerable on any machine.

Usage:
  tools/bake_textures.py           bake every tile
  tools/bake_textures.py --check   verify baked PNGs match the text grids (exit 1 if not)
"""

from __future__ import annotations

import argparse
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TEXTURE_ROOT = ROOT / "textures"
PALETTE_FILE = TEXTURE_ROOT / "palette.txt"
OUT_DIR = TEXTURE_ROOT / "baked"
GRID_SIZE = 16


def load_palette(path: Path) -> dict[str, tuple[int, int, int]]:
    palette: dict[str, tuple[int, int, int]] = {}
    for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        if len(parts) < 2 or len(parts[0]) != 1:
            raise ValueError(f"{path.name}:{number}: expected '<char> <#rrggbb>'")
        char, hex_colour = parts[0], parts[1]
        if len(hex_colour) != 7 or not hex_colour.startswith("#"):
            raise ValueError(f"{path.name}:{number}: bad colour {hex_colour!r}")
        try:
            colour = (
                int(hex_colour[1:3], 16),
                int(hex_colour[3:5], 16),
                int(hex_colour[5:7], 16),
            )
        except ValueError as error:
            raise ValueError(f"{path.name}:{number}: bad colour {hex_colour!r}") from error
        if char in palette:
            raise ValueError(f"{path.name}:{number}: palette char {char!r} repeated")
        palette[char] = colour
    return palette


def load_grid(path: Path) -> list[str]:
    lines = path.read_text(encoding="utf-8").splitlines()
    if len(lines) != GRID_SIZE:
        raise ValueError(f"{path.name}: expected {GRID_SIZE} rows, got {len(lines)}")
    for number, line in enumerate(lines, start=1):
        if len(line) != GRID_SIZE:
            raise ValueError(f"{path.name}:{number}: expected {GRID_SIZE} columns, got {len(line)}")
    return lines


def png_chunk(kind: bytes, data: bytes) -> bytes:
    checksum = zlib.crc32(kind + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", checksum)


def encode_png(width: int, height: int, rgba: bytes) -> bytes:
    stride = width * 4
    raw = b"".join(b"\x00" + rgba[row * stride : (row + 1) * stride] for row in range(height))
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", header)
        + png_chunk(b"IDAT", zlib.compress(raw, 9))
        + png_chunk(b"IEND", b"")
    )


def bake_tile(grid: list[str], palette: dict[str, tuple[int, int, int]], name: str) -> bytes:
    pixels = bytearray()
    for row_number, row in enumerate(grid, start=1):
        for char in row:
            if char not in palette:
                raise ValueError(f"{name}.txt:{row_number}: char {char!r} is not in the palette")
            red, green, blue = palette[char]
            pixels.extend((red, green, blue, 255))
    return bytes(pixels)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="verify baked PNGs are current")
    args = parser.parse_args()

    palette = load_palette(PALETTE_FILE)
    tiles = sorted(
        path
        for path in TEXTURE_ROOT.rglob("*.txt")
        if path.name != "palette.txt" and OUT_DIR not in path.parents
    )
    if not tiles:
        print(f"bake_textures: no tiles under {TEXTURE_ROOT}", file=sys.stderr)
        return 1
    names = [tile.stem for tile in tiles]
    if len(set(names)) != len(names):
        print("bake_textures: two tiles share a name", file=sys.stderr)
        return 1

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    stale: list[str] = []
    for tile in tiles:
        grid = load_grid(tile)
        png = encode_png(GRID_SIZE, GRID_SIZE, bake_tile(grid, palette, tile.stem))
        out = OUT_DIR / f"{tile.stem}.png"
        if args.check:
            if not out.exists() or out.read_bytes() != png:
                stale.append(out.relative_to(ROOT).as_posix())
        else:
            out.write_bytes(png)

    if args.check:
        if stale:
            print(
                "bake_textures: stale baked textures (run `make textures`):\n  "
                + "\n  ".join(stale),
                file=sys.stderr,
            )
            return 1
        print(f"bake_textures: {len(tiles)} baked textures match their grids")
        return 0

    print(f"bake_textures: baked {len(tiles)} textures")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
