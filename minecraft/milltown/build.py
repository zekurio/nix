"""Rebuild Milltown.mrpack offline with Python 3.11 or newer."""

import io
import json
from pathlib import Path
import tomllib
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

BASE = Path(__file__).resolve().parent
PROJECTS = BASE / "projects"


def write(archive, name, data):
    # Fixed ZIP timestamps keep the pack stable across checkouts.
    archive.writestr(ZipInfo(name), data, compress_type=ZIP_DEFLATED)


def build():
    index = (BASE / "modrinth.index.json").read_bytes()
    json.loads(index)
    metadata = tomllib.loads((PROJECTS / "META-INF/neoforge.mods.toml").read_text())
    version = metadata["mods"][0]["version"]
    jar = io.BytesIO()
    with ZipFile(jar, "w") as module:
        for path in sorted(PROJECTS.rglob("*")):
            if path.suffix not in {".json", ".toml"} or not path.is_file():
                continue
            data = path.read_bytes()
            if path.suffix == ".json":
                json.loads(data)
            write(module, path.relative_to(PROJECTS).as_posix(), data)

    with ZipFile(BASE / "Milltown.mrpack", "w") as pack:
        write(pack, "modrinth.index.json", index)
        write(pack, f"overrides/mods/milltown-{version}.jar", jar.getvalue())


if __name__ == "__main__":
    build()
