"""Rebuild Bramble.mrpack offline with Python 3.11 or newer."""

import json
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

BASE = Path(__file__).resolve().parent


def write(archive, name, data):
    # Fixed ZIP timestamps keep the pack stable across checkouts.
    archive.writestr(ZipInfo(name), data, compress_type=ZIP_DEFLATED)


def build():
    index = (BASE / "modrinth.index.json").read_bytes()
    json.loads(index)
    with ZipFile(BASE / "Bramble.mrpack", "w") as pack:
        write(pack, "modrinth.index.json", index)


if __name__ == "__main__":
    build()
