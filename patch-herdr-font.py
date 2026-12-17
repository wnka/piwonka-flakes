#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = ["fonttools==4.69.1"]
# ///
"""Build Berkeley Mono Graph locally and select it in Herdr Desktop."""

import argparse
import hashlib
import json
import os
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

FAMILY = "Berkeley Mono Graph"
CODES = range(0xF5D0, 0xF60E)
REV = "e01d9d8873745d19440a2207c5d2df9c890b6d43"
SOURCES = {
    "FlogSymbols.ttf": "a46c5fe0c5147f4bea5767d9484744c6d29c0c8d719d9402ded9b132afdeb512",
    "LICENSE": "3fc647b21e332995aae38cde55146364c86575c5cc56cace16ba97a64e018af6",
}


def download(folder):
    for name, digest in SOURCES.items():
        url = f"https://raw.githubusercontent.com/rbong/flog-symbols/{REV}/{name}"
        data = subprocess.check_output(["curl", "-fsSL", url])
        if hashlib.sha256(data).hexdigest() != digest:
            raise SystemExit(f"Checksum mismatch for {name}")
        (folder / name).write_bytes(data)


def patch(source, symbols, folder):
    font = TTFont(source, recalcTimestamp=False)
    names = font["name"]
    cmap = font.getBestCmap()
    if "CFF " not in font or set(CODES).intersection(cmap):
        raise SystemExit(f"Expected an unpatched CFF OpenType font at {source}")

    # Keep the style names and give each face a distinct PostScript and unique ID.
    for record in names.names:
        if record.nameID in (1, 3, 4, 6, 16, 21, 25):
            text = record.toUnicode().replace("Berkeley Mono", FAMILY)
            text = text.replace("BerkeleyMono", "BerkeleyMonoGraph")
            if record.nameID == 3:
                text += "-Graph"
            record.string = text.encode(record.getEncoding())

    cff = font["CFF "].cff
    top = cff.topDictIndex[0]
    cff.fontNames[0] = names.getDebugName(6)
    top.FamilyName = FAMILY
    top.FullName = names.getDebugName(4)
    chars = top.CharStrings

    # Fit the Flog cell to Berkeley's advance and baseline, preserving the
    # small overlap at the edges that connects lines across adjacent cells.
    width = font["hmtx"][cmap[ord("M")]][0]
    metrics = font["hhea"]
    src = symbols["hhea"]
    scale = (metrics.ascent - metrics.descent) / (src.ascent - src.descent)
    shift = metrics.descent - scale * src.descent
    glyphs = symbols.getGlyphSet()
    for code in CODES:
        name = f"uni{code:04X}"
        glyph = glyphs[symbols.getBestCmap()[code]]
        advance = (
            None
            if width == top.Private.defaultWidthX
            else width - top.Private.nominalWidthX
        )
        pen = T2CharStringPen(advance, None)
        glyph.draw(TransformPen(pen, (width / glyph.width, 0, 0, scale, 0, shift)))
        char = pen.getCharString(private=top.Private, globalSubrs=cff.GlobalSubrs)
        bounds = BoundsPen(None)
        char.draw(bounds)
        chars.charStrings[name] = len(chars.charStringsIndex)
        chars.charStringsIndex.append(char)
        top.charset.append(name)
        font["hmtx"][name] = (width, round(bounds.bounds[0]))
        for table in font["cmap"].tables:
            if table.isUnicode() and table.format in (4, 12):
                table.cmap[code] = name

    font.setGlyphOrder(top.charset)
    font["maxp"].numGlyphs = len(top.charset)
    output = folder / source.name.replace(
        "BerkeleyMono-", "BerkeleyMonoGraph-"
    ).replace("Bold-Oblique", "BoldOblique")
    font.save(output)
    with TTFont(output) as check:
        patched = check.getGlyphSet()
        for code in CODES:
            glyph = patched[check.getBestCmap()[code]]
            bounds = BoundsPen(None)
            glyph.draw(bounds)
            if not bounds.bounds or glyph.width != width:
                raise SystemExit(f"Invalid U+{code:04X} in {output.name}")
    return output


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "source",
        type=Path,
        nargs="?",
        default=Path.home() / "Library/Fonts",
        help="directory containing the original Berkeley Mono OTF files",
    )
    args = parser.parse_args()
    faces = [
        args.source / f"BerkeleyMono-{style}.otf"
        for style in ("Regular", "Bold", "Oblique", "Bold-Oblique")
    ]
    for face in faces:
        if not face.is_file():
            parser.error(
                f"Missing {face}. Pass the directory containing the four original OTF files."
            )

    home = Path(os.environ.get("HERDR_APP_HOME") or Path.home() / ".config/herdr-app")
    settings = home / "settings.json"
    config = json.loads(settings.read_text()) if settings.exists() else {}
    fonts = home / "fonts"
    fonts.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=home) as tmp:
        stage = Path(tmp)
        download(stage)
        with TTFont(stage / "FlogSymbols.ttf") as symbols:
            outputs = [patch(face, symbols, stage) for face in faces]
        for output in outputs:
            output.replace(fonts / output.name)
        (stage / "LICENSE").replace(fonts / "FlogSymbols-LICENSE.txt")
        if config.get("font") != FAMILY:
            config["font"] = FAMILY
            updated = stage / "settings.json"
            updated.write_text(json.dumps(config, indent=2, ensure_ascii=False) + "\n")
            updated.replace(settings)
    print(f"Installed {FAMILY} in {fonts} and selected it in Herdr Desktop.")


if __name__ == "__main__":
    main()
