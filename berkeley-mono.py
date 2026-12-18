#!/usr/bin/env python3
"""Restore Berkeley Mono and Herdr's patched copies from one 1Password Document."""

import argparse
import io
import os
import subprocess
import sys
from pathlib import Path
from tempfile import NamedTemporaryFile
from zipfile import ZIP_DEFLATED, BadZipFile, ZipFile

TITLE = "Berkeley Mono OTF"
ORIGINAL = Path.home() / "Library/Fonts"
PATCHED = (
    Path(os.environ.get("HERDR_APP_HOME") or Path.home() / ".config/herdr-app")
    / "fonts"
)
LICENSE = "patched/FlogSymbols-LICENSE.txt"
FILES = {}
for style in ("Regular", "Bold", "Oblique", "Bold-Oblique"):
    base = ORIGINAL / f"BerkeleyMono-{style}.otf"
    graph = PATCHED / f"BerkeleyMonoGraph-{style.replace('-', '')}.otf"
    FILES[f"original/{base.name}"] = base
    FILES[f"patched/{graph.name}"] = graph
FILES[LICENSE] = PATCHED / "FlogSymbols-LICENSE.txt"


def validate(name, data):
    if name == LICENSE:
        if not data.startswith(b"MIT License"):
            raise ValueError("Invalid Flog Symbols license")
    elif not data.startswith(b"OTTO") or len(data) < 1024:
        raise ValueError(f"Invalid OpenType font: {name}")
    return data


def download():
    return subprocess.check_output(["op", "document", "get", TITLE], timeout=90)


def unpack(data):
    # Read only expected files into memory. Never extract paths supplied by the ZIP.
    with ZipFile(io.BytesIO(data)) as files:
        result = {}
        for name in FILES:
            if files.getinfo(name).file_size > 10_000_000:
                raise ValueError(f"Unexpected size: {name}")
            result[name] = validate(name, files.read(name))
        return result


def save(update):
    local = {name: validate(name, path.read_bytes()) for name, path in FILES.items()}
    archive = io.BytesIO()
    with ZipFile(archive, "w", ZIP_DEFLATED) as files:
        for name, data in local.items():
            files.writestr(name, data)
    payload = archive.getvalue()
    if unpack(payload) != local:
        raise ValueError("ZIP verification failed")
    if update:
        current = download()
        with ZipFile(io.BytesIO(current)) as old:
            names = set(old.namelist())
            originals = {
                path.name: local[key]
                for key, path in FILES.items()
                if key.startswith("original/")
            }
            if names == set(originals):
                if any(old.read(name) != data for name, data in originals.items()):
                    raise ValueError(
                        "Originals differ from the old archive. Check them before migrating."
                    )
            elif names != set(FILES):
                raise ValueError(
                    "Unexpected Document contents. Refusing to replace it."
                )
            elif unpack(current) == local:
                print("1Password already has both font families.")
                return
        action = ["edit", TITLE, "-"]
    else:
        action = ["create", "-", "--title", TITLE]
    subprocess.run(
        ["op", "document", *action, "--file-name", "BerkeleyMono.zip"],
        input=payload,
        check=True,
        stdout=subprocess.DEVNULL,
    )
    if unpack(download()) != local:
        raise ValueError("Uploaded files differ from local copies")
    print(f"Verified both font families in 1Password Document '{TITLE}'.")


def restore():
    missing = {
        name: path
        for name, path in FILES.items()
        if not path.exists() or not path.stat().st_size
    }
    if not missing:
        return
    contents = unpack(download())
    for name, path in missing.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        with NamedTemporaryFile(dir=path.parent, delete=False) as temp:
            try:
                temp.write(contents[name])
                temp.close()
                os.replace(temp.name, path)
            finally:
                Path(temp.name).unlink(missing_ok=True)
    print(f"Restored {len(missing)} Berkeley Mono files from 1Password.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument(
        "--save", action="store_true", help="create a new 1Password Document"
    )
    mode.add_argument(
        "--update", action="store_true", help="update the existing Document in place"
    )
    args = parser.parse_args()
    try:
        if args.save or args.update:
            save(args.update)
        else:
            restore()
    except (
        OSError,
        subprocess.SubprocessError,
        BadZipFile,
        KeyError,
        ValueError,
    ) as error:
        sys.exit(f"Berkeley Mono: {error}")
