"""Merge settings into Codex's config.toml.

Codex writes config.toml itself, for example to trust a project or save the
model /model picked, so everything else in it survives. tomllib keeps no
comments, so a rewrite drops any.
"""

import argparse
import copy
import fcntl
import json
import os
from pathlib import Path
import sys
import tempfile
import tomllib

import tomli_w


def warn(message):
    print(f"codex-config: {message}", file=sys.stderr)


def write_atomic(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=f".{path.name}-", dir=path.parent)
    try:
        with os.fdopen(fd, "wb") as output:
            output.write(data)
            output.flush()
            os.fsync(output.fileno())
        os.chmod(temporary, 0o600)
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


def merge(base, extra):
    for key, value in extra.items():
        if isinstance(value, dict) and isinstance(base.get(key), dict):
            merge(base[key], value)
        else:
            base[key] = value


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path, required=True)
    parser.add_argument("--settings", type=json.loads, required=True)
    args = parser.parse_args(argv)

    path = args.config
    path.parent.mkdir(parents=True, exist_ok=True)
    # Serialize concurrent activations.
    with path.with_name(f".{path.name}.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        original = tomllib.loads(path.read_text()) if path.exists() else {}
        config = copy.deepcopy(original)
        merge(config, args.settings)
        if config != original or not path.exists():
            write_atomic(path, tomli_w.dumps(config).encode())


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        warn(str(error))
        sys.exit(1)
