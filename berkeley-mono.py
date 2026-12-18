#!/usr/bin/env python3
"""Restore missing Berkeley Mono originals, or explicitly save them to 1Password."""

import argparse
import io
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, BadZipFile, ZipFile

TITLE = "Berkeley Mono OTF"
FONTS = Path.home() / "Library/Fonts"
NAMES = [
    f"BerkeleyMono-{style}.otf"
    for style in ("Regular", "Bold", "Oblique", "Bold-Oblique")
]


def validate(name, data):
    if not data.startswith(b"OTTO") or len(data) < 1024:
        raise ValueError(f"Invalid OpenType font: {name}")
    return data


def save():
    # op creates documents in the account's personal vault by default.
    archive = io.BytesIO()
    with ZipFile(archive, "w", ZIP_DEFLATED) as files:
        for name in NAMES:
            files.writestr(name, validate(name, (FONTS / name).read_bytes()))
    subprocess.run(
        [
            "op",
            "document",
            "create",
            "-",
            "--title",
            TITLE,
            "--file-name",
            "BerkeleyMono.zip",
        ],
        input=archive.getvalue(),
        check=True,
        stdout=subprocess.DEVNULL,
    )
    print(f"Created 1Password Document '{TITLE}'.")


def restore():
    missing = [
        name
        for name in NAMES
        if not (FONTS / name).exists() or not (FONTS / name).stat().st_size
    ]
    if not missing:
        return
    data = subprocess.check_output(["op", "document", "get", TITLE], timeout=90)
    FONTS.mkdir(parents=True, exist_ok=True)
    with ZipFile(io.BytesIO(data)) as files, TemporaryDirectory(dir=FONTS) as folder:
        # Validate all four entries before installing anything. Never extract archive paths.
        for name in NAMES:
            if files.getinfo(name).file_size > 10_000_000:
                raise ValueError(f"Unexpected font size: {name}")
            (Path(folder) / name).write_bytes(validate(name, files.read(name)))
        for name in missing:
            (Path(folder) / name).replace(FONTS / name)
    print(f"Restored {len(missing)} Berkeley Mono font(s) from 1Password.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--save", action="store_true", help="create a new 1Password Document"
    )
    args = parser.parse_args()
    try:
        save() if args.save else restore()
    except (
        OSError,
        subprocess.SubprocessError,
        BadZipFile,
        KeyError,
        ValueError,
    ) as error:
        sys.exit(f"Berkeley Mono: {error}")
