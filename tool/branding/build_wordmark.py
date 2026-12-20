#!/usr/bin/env python3
"""Builds the brand wordmark outlines from the bundled Archivo face.

The wordmark is the brand name in lowercase, Archivo at weight 800, with each
letter one even step wider than the last (78% to 125% width) while keeping the
space around it that it has at 78%, and a t whose crossbar reaches out into a
plus. No font can set that as text, so this script draws it once as outlines
and writes them where each surface reads them:

- tool/branding/wordmark.generated.json, which generate_catch_icon.swift
  draws the launcher icons and the Host marks from
- packages/catch_ui/lib/src/brand/catch_wordmark_outline.dart (Flutter)
- packages/web-ui/src/components/catchWordmarkOutline.ts (React)
- assets/branding/outmore_wordmark.svg, a preview for people
- packages/catch_ui/lib/src/brand/catch_brand_reel_outlines.dart, the two
  stacked lines and the words the launch reel turns them into (Flutter)

Every outline is one SVG path of absolute M, L, Q, C and Z commands in font
units (1000 to the em), y down, the baseline at y 0 and the ink starting at
x 0. Run it from the repository root after the brand name or the font changes:

    python3 -m pip install fonttools
    python3 tool/branding/build_wordmark.py
"""

from __future__ import annotations

import json
import subprocess
import re
from pathlib import Path

from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = Path.cwd()
FONT = ROOT / "packages/catch_ui/assets/fonts/Archivo-Roman-VF.ttf"
BRAND = ROOT / "packages/brand/brand.json"
JSON_OUT = ROOT / "tool/branding/wordmark.generated.json"
DART_OUT = ROOT / "packages/catch_ui/lib/src/brand/catch_wordmark_outline.dart"
TS_OUT = ROOT / "packages/web-ui/src/components/catchWordmarkOutline.ts"
SVG_OUT = ROOT / "assets/branding/outmore_wordmark.svg"
REEL_OUT = ROOT / "packages/catch_ui/lib/src/brand/catch_brand_reel_outlines.dart"

WEIGHT = 800
NARROWEST = 78.0  # the first letter's width, and the width the spacing comes from
WIDEST = 125.0  # the last letter's width
TRACKING = -30  # -0.03em, the wordmark's tracking since the first rebrand
PLUS_ARM = 1.31  # each plus arm, against the t's own crossbar reach
PRODUCT_LINE = "host"
# Under the stack the Host icon sets the product line this far below the
# second line's baseline, at this share of the stack's size;
# generate_catch_icon.swift's drawStack draws the same.
PRODUCT_LEAD = 500
PRODUCT_SCALE = 0.6
# The launch reel's other words. Each line keeps its own word count's worth of
# the wordmark's widening: a word in the top line widens as the top of the
# stack does, a word in the bottom line as the bottom does. Only the
# wordmark's own t is crossed into a plus.
REEL_TOP_WORDS = ["run", "dance", "meet"]
REEL_BOTTOM_WORDS = ["tonight", "together", "again"]
# The lead from the first line's baseline to the second's, as the icon sets it.
STACK_LEAD = 690

_instances: dict[float, tuple] = {}
_NUM = r"(-?[\d.]+)"


def _instance(width: float):
    width = round(width, 1)
    if width not in _instances:
        font = instantiateVariableFont(TTFont(FONT), {"wght": WEIGHT, "wdth": width})
        _instances[width] = (font.getGlyphSet(), font.getBestCmap(), font)
    return _instances[width]


def _glyph(char: str, width: float):
    glyphs, cmap, _ = _instance(width)
    return glyphs, glyphs[cmap[ord(char)]]


def _svg(char: str, width: float) -> str:
    glyphs, glyph = _glyph(char, width)
    pen = SVGPathPen(glyphs)
    glyph.draw(pen)
    return re.sub(r"-?\d+\.\d+", lambda m: f"{float(m.group()):.1f}", pen.getCommands())


def _ink(char: str, width: float) -> tuple[float, float, float]:
    """Ink left, ink right and advance of a letter."""
    glyphs, glyph = _glyph(char, width)
    pen = BoundsPen(glyphs)
    glyph.draw(pen)
    return pen.bounds[0], pen.bounds[2], glyph.width


def _plus_t(width: float) -> tuple[str, float, float]:
    """The t with its crossbar reaching out into a plus: path, ink left, ink right.

    Archivo's t at weight 800 draws its stem's left side, the crossbar and the
    stem's right side as one run of straight segments; this rebuilds that run
    with equal arms each side of the stem, a deeper bar and a short stem above
    it, and keeps the curved foot.
    """
    path = _svg("t", width)
    match = re.search(
        _NUM + " " + _NUM + r"V" + _NUM + "H" + _NUM + "V" + _NUM + "H" + _NUM + "L"
        + _NUM + " " + _NUM + "H" + _NUM + "V" + _NUM + "H" + _NUM + "V" + _NUM + "H"
        + _NUM + "V",
        path,
    )
    if match is None:
        raise SystemExit(f"Archivo's t at {width}% no longer has the expected crossbar run.")
    stem_left, _, bar_bottom, _, bar_top, _, _, _, stem_right, _, reach, _, _ = map(
        float, match.groups()
    )
    arm = (reach - stem_right) * PLUS_ARM
    depth = bar_top - bar_bottom
    bottom, top = bar_bottom - 0.06 * depth, bar_top + 0.11 * depth
    run = (
        f"V{bottom:.1f}H{stem_left - arm:.1f}V{top:.1f}H{stem_left:.1f}V{top + arm:.1f}"
        f"H{stem_right:.1f}V{top:.1f}H{stem_right + arm:.1f}V{bottom:.1f}H{stem_right:.1f}V"
    )
    rebuilt = path[: match.start(3) - 1] + run + path[match.end():]
    rebuilt = rebuilt.replace(f"H{reach:.1f}V", f"H{stem_right + arm:.1f}V")
    return rebuilt, stem_left - arm, stem_right + arm


def _sidebearings(char: str) -> tuple[float, float]:
    left, right, advance = _ink(char, NARROWEST)
    return left, advance - right


def _absolute(path: str, dx: float) -> list[tuple]:
    """Parses fontTools' absolute path into M/L/Q/C/Z segments, moved by dx and flipped y down."""
    tokens = re.findall(r"[MLHVQCZ]|-?[\d.]+", path)
    segments: list[tuple] = []
    x = y = 0.0
    i = 0

    def take(count: int) -> list[float]:
        nonlocal i
        values = [float(t) for t in tokens[i : i + count]]
        i += count
        return values

    command = ""
    while i < len(tokens):
        if tokens[i].isalpha():
            command = tokens[i]
            i += 1
            if command == "Z":
                segments.append(("Z",))
                continue
        if command in "ML":
            x, y = take(2)
            segments.append((command, x + dx, -y))
        elif command == "H":
            (x,) = take(1)
            segments.append(("L", x + dx, -y))
        elif command == "V":
            (y,) = take(1)
            segments.append(("L", x + dx, -y))
        elif command == "Q":
            x1, y1, x, y = take(4)
            segments.append(("Q", x1 + dx, -y1, x + dx, -y))
        elif command == "C":
            x1, y1, x2, y2, x, y = take(6)
            segments.append(("C", x1 + dx, -y1, x2 + dx, -y2, x + dx, -y))
        else:
            raise SystemExit(f"Unexpected path command {command!r}.")
    return segments


def _path(segments: list[tuple]) -> str:
    def num(value: float) -> str:
        text = f"{value:.1f}".rstrip("0").rstrip(".")
        return "0" if text in ("-0", "") else text

    return "".join(s[0] + " ".join(num(v) for v in s[1:]) for s in segments)


def _line(text: str, widths: list[float], plus: bool) -> dict:
    """Lays letters out with their 78% spacing; the ink starts at x 0."""
    segments: list[tuple] = []
    previous_right = previous_char = None
    for char, width in zip(text, widths):
        if char == "t" and plus:
            path, ink_left, ink_right = _plus_t(width)
        else:
            path = _svg(char, width)
            ink_left, ink_right, _ = _ink(char, width)
        if previous_right is None:
            left = 0.0
        else:
            left = (
                previous_right
                + _sidebearings(previous_char)[1]
                + _sidebearings(char)[0]
                + TRACKING
            )
        dx = left - ink_left
        segments += _absolute(path, dx)
        previous_right, previous_char = dx + ink_right, char
    ys = [v for s in segments for v in s[2::2]]
    return {
        "text": text,
        "width": round(previous_right, 1),
        "top": round(min(ys), 1),
        "bottom": round(max(ys), 1),
        "path": _path(segments),
    }


def _widths(count: int) -> list[float]:
    if count == 1:
        return [NARROWEST]
    return [NARROWEST + (WIDEST - NARROWEST) * i / (count - 1) for i in range(count)]


def _ramp(count: int, first: float, last: float) -> list[float]:
    if count == 1:
        return [first]
    return [first + (last - first) * i / (count - 1) for i in range(count)]


def _dart_string(path: str, indent: str = "    ") -> str:
    chunks = [path[i : i + 60] for i in range(0, len(path), 60)]
    return "\n".join(f"{indent}'{c}'" for c in chunks)


def _write_reel(record: dict, widths: list[float], split: int, header: str) -> None:
    top = record["outlines"]["stackTop"]
    bottom = record["outlines"]["stackBottom"]
    host = record["outlines"]["productLine"]
    top_words = [_line(w, _ramp(len(w), widths[0], widths[split - 1]), plus=False) for w in REEL_TOP_WORDS]
    bottom_words = [_line(w, _ramp(len(w), widths[split], widths[-1]), plus=False) for w in REEL_BOTTOM_WORDS]

    def entry(o: dict) -> str:
        return (
            "  CatchBrandReelWord(\n"
            f"    slug: '{o['text']}',\n"
            f"    width: {o['width']},\n"
            "    path:\n"
            + _dart_string(o["path"], "        ")
            + ",\n  ),\n"
        )

    REEL_OUT.write_text(
        f"// {header}\n"
        "// catch_ui: export show CatchBrandReelWord\n\n"
        "import 'package:flutter/foundation.dart';\n\n"
        "/// One word of the launch reel drawn as an outline: an SVG path of\n"
        "/// absolute M, L, Q, C and Z commands in font units (1000 to the em),\n"
        "/// y down, the baseline at y 0 and the ink starting at x 0.\n"
        "@immutable\n"
        "class CatchBrandReelWord {\n"
        "  const CatchBrandReelWord({\n"
        "    required this.slug,\n"
        "    required this.width,\n"
        "    required this.path,\n"
        "  });\n\n"
        "  /// Which word this outline draws: an identifier, never shown as text\n"
        "  /// (the reel's semantics carry the app's name).\n"
        "  final String slug;\n\n"
        "  /// The width of the ink, in font units.\n"
        "  final double width;\n\n"
        "  final String path;\n"
        "}\n\n"
        "/// The wordmark's first line in the stack, as the app icon sets it.\n"
        "const catchBrandReelStackTop = CatchBrandReelWord(\n"
        f"  slug: '{top['text']}',\n"
        f"  width: {top['width']},\n"
        "  path:\n" + _dart_string(top["path"]) + ",\n);\n\n"
        "/// The wordmark's second line in the stack.\n"
        "const catchBrandReelStackBottom = CatchBrandReelWord(\n"
        f"  slug: '{bottom['text']}',\n"
        f"  width: {bottom['width']},\n"
        "  path:\n" + _dart_string(bottom["path"]) + ",\n);\n\n"
        "/// The words the top line turns into, in the order the reel shows them.\n"
        "const catchBrandReelTopWords = <CatchBrandReelWord>[\n"
        + "".join(entry(o) for o in top_words)
        + "];\n\n"
        "/// The words the bottom line turns into, in the order the reel shows them.\n"
        "const catchBrandReelBottomWords = <CatchBrandReelWord>[\n"
        + "".join(entry(o) for o in bottom_words)
        + "];\n\n"
        "/// From the first line's baseline to the second's, in font units.\n"
        f"const catchBrandReelStackLead = {float(STACK_LEAD)};\n\n"
        "/// The line ascent of Archivo, from the top of a wordmark's box to its\n"
        "/// baseline, in font units.\n"
        f"const catchBrandReelLineAscent = {float(record['ascent'])};\n\n"
        "/// Where the second line starts on the wordmark's one line, in font units.\n"
        f"const catchBrandReelJoinOffset = {round(record['outlines']['wordmark']['width'] - bottom['width'], 1)};\n\n"
        "/// The Host product line, as the Host icon and the Host wordmark set it.\n"
        "const catchBrandReelHostLine = CatchBrandReelWord(\n"
        f"  slug: '{host['text']}',\n"
        f"  width: {host['width']},\n"
        "  path:\n" + _dart_string(host["path"]) + ",\n);\n\n"
        "/// The lowest ink of the Host line below its baseline, in font units.\n"
        f"const catchBrandReelHostInkBottom = {float(host['bottom'])};\n\n"
        "/// Where the Host line's ink starts on the wordmark's one line, after a\n"
        "/// word space, in font units.\n"
        f"const catchBrandReelHostOffset = {round(record['outlines']['wordmark']['width'] + record['wordGap'], 1)};\n\n"
        "/// Under the stack: the Host line's baseline below the second line's, in\n"
        "/// the stack's font units, and its size against the stack's.\n"
        f"const catchBrandReelHostLead = {float(PRODUCT_LEAD)};\n"
        f"const catchBrandReelHostScale = {PRODUCT_SCALE};\n"
    )


def main() -> None:
    name = json.loads(BRAND.read_text())["name"].lower()
    if " " in name:
        raise SystemExit("The wordmark is one word; split product lines out of brand.json's name.")
    widths = _widths(len(name))
    # The app icon stacks the name in two lines: out over more.
    split = len(name) - 4 if name.endswith("more") else len(name) // 2
    _, _, font = _instance(NARROWEST)
    hhea = font["hhea"]
    record = {
        "source": str(FONT.relative_to(ROOT)),
        "unitsPerEm": font["head"].unitsPerEm,
        "weight": WEIGHT,
        "widths": [round(w, 1) for w in widths],
        "tracking": TRACKING,
        "ascent": hhea.ascent,
        "descent": -hhea.descent,
        # The ink gap between the wordmark and a product line on its line: the
        # last letter's space, a word space and the product line's first space.
        "wordGap": round(
            _sidebearings(name[-1])[1]
            + _instance(NARROWEST)[0][_instance(NARROWEST)[1][ord(" ")]].width
            + _sidebearings(PRODUCT_LINE[0])[0]
            + 2 * TRACKING,
            1,
        ),
        # The same gap before a product line set as text, whose box starts
        # with its first letter's own space.
        "textGap": round(
            _sidebearings(name[-1])[1]
            + _instance(NARROWEST)[0][_instance(NARROWEST)[1][ord(" ")]].width
            + 2 * TRACKING,
            1,
        ),
        "outlines": {
            "wordmark": _line(name, widths, plus=True),
            "stackTop": _line(name[:split], widths[:split], plus=True),
            "stackBottom": _line(name[split:], widths[split:], plus=True),
            "productLine": _line(PRODUCT_LINE, [NARROWEST] * len(PRODUCT_LINE), plus=False),
        },
    }
    JSON_OUT.write_text(json.dumps(record, indent=2) + "\n")

    mark = record["outlines"]["wordmark"]
    header = "Generated by tool/branding/build_wordmark.py. Do not edit."
    chunks = [mark["path"][i : i + 64] for i in range(0, len(mark["path"]), 64)]
    DART_OUT.parent.mkdir(parents=True, exist_ok=True)
    DART_OUT.write_text(
        f"// {header}\n"
        "// catch_ui: internal\n\n"
        "/// The outline of the wordmark: one SVG path of absolute M, L, Q, C and Z\n"
        "/// commands in font units (1000 to the em), y down, the baseline at y 0\n"
        "/// and the ink starting at x 0.\n"
        "const catchWordmarkOutlinePath =\n"
        + "\n".join(f"    '{c}'" for c in chunks)
        + ";\n\n"
        "/// The width, top and bottom of the ink, in font units.\n"
        f"const catchWordmarkOutlineWidth = {mark['width']};\n"
        f"const catchWordmarkOutlineTop = {mark['top']};\n"
        f"const catchWordmarkOutlineBottom = {mark['bottom']};\n\n"
        "/// The line ascent and descent of Archivo, so the wordmark box matches a\n"
        "/// line of text at the same size.\n"
        f"const catchWordmarkLineAscent = {float(record['ascent'])};\n"
        f"const catchWordmarkLineDescent = {float(record['descent'])};\n\n"
        "/// The gap between the ink and a product line set as text after it.\n"
        f"const catchWordmarkTextGap = {record['textGap']};\n"
    )
    TS_OUT.write_text(
        f"// {header}\n\n"
        "/**\n"
        " * The outline of the wordmark: one SVG path of absolute M, L, Q, C and Z\n"
        " * commands in font units (1000 to the em), y down, the baseline at y 0 and\n"
        " * the ink starting at x 0, with the extent of the ink, the line\n"
        " * metrics of Archivo and the gap before a product line set as text.\n"
        " */\n"
        "export const catchWordmarkOutline = {\n"
        f"  path: {json.dumps(mark['path'])},\n"
        f"  width: {mark['width']},\n"
        f"  top: {mark['top']},\n"
        f"  bottom: {mark['bottom']},\n"
        f"  ascent: {record['ascent']},\n"
        f"  descent: {record['descent']},\n"
        f"  textGap: {record['textGap']},\n"
        "} as const;\n"
    )
    pad = 40
    SVG_OUT.write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{-pad} {mark["top"] - pad:.1f} '
        f'{mark["width"] + 2 * pad:.1f} {mark["bottom"] - mark["top"] + 2 * pad:.1f}">'
        f'<path fill="#141114" d="{mark["path"]}"/></svg>\n'
    )
    _write_reel(record, widths, split, header)
    # Commit hooks run dart format; match them so a regeneration is a no-op.
    subprocess.run(["dart", "format", str(DART_OUT), str(REEL_OUT)], check=True, capture_output=True)
    print(f"Wordmark {name!r}: widths {record['widths']}, ink {mark['width']} wide.")


if __name__ == "__main__":
    main()
