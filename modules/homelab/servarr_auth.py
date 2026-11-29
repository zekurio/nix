"""Provision the shared admin user in a Servarr SQLite database.

Servarr stores Web UI users in SQLite rather than its environment-backed host
settings. Match UserService's PBKDF2-HMAC-SHA512 parameters and tolerate brief
startup/migration locks while the service boots.
"""

import base64
import binascii
from contextlib import closing
import hashlib
import hmac
import os
import sqlite3
import sys
import time
import uuid


def _connect(database: str) -> sqlite3.Connection:
    conn = sqlite3.connect(database, timeout=10.0)
    conn.execute("PRAGMA busy_timeout = 10000")
    return conn


def wait_for_users_table(database: str, timeout_s: float = 60.0) -> None:
    deadline = time.monotonic() + timeout_s
    while True:
        if os.path.exists(database):
            try:
                with closing(_connect(database)) as conn:
                    row = conn.execute(
                        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'Users'"
                    ).fetchone()
                if row is not None:
                    return
            except sqlite3.OperationalError:
                # Fresh databases may still be locked or migrating while Servarr starts.
                pass
        if time.monotonic() >= deadline:
            raise TimeoutError(f"Users table was not created in {database}")
        time.sleep(1)


def _password_matches(
    password: bytes,
    username: str,
    current_username: str | None,
    current_hash: str | None,
    current_salt: str | None,
    iterations: int | None,
) -> bool:
    if not (current_username == username and current_hash and current_salt and iterations):
        return False
    try:
        salt_bytes = base64.b64decode(current_salt, validate=True)
    except (binascii.Error, ValueError):
        return False
    expected = base64.b64encode(
        hashlib.pbkdf2_hmac("sha512", password, salt_bytes, int(iterations), 32)
    ).decode()
    return hmac.compare_digest(current_hash, expected)


def provision(database: str, password_file: str, username: str, timeout_s: float = 60.0) -> bool:
    with open(password_file, "rb") as handle:
        password = handle.read().rstrip(b"\r\n")
    if not password:
        raise ValueError("admin password must not be empty")

    wait_for_users_table(database, timeout_s=timeout_s)

    deadline = time.monotonic() + min(timeout_s, 30.0)
    while True:
        try:
            with closing(_connect(database)) as conn, conn:
                user = conn.execute(
                    'SELECT "Id", "Username", "Password", "Salt", "Iterations" '
                    'FROM "Users" ORDER BY "Id" LIMIT 1'
                ).fetchone()
                if user is not None:
                    user_id, current_username, current_hash, current_salt, iterations = user
                    if _password_matches(
                        password,
                        username,
                        current_username,
                        current_hash,
                        current_salt,
                        iterations,
                    ):
                        return False

                iterations = 10000
                salt = os.urandom(16)
                password_hash = base64.b64encode(
                    hashlib.pbkdf2_hmac("sha512", password, salt, iterations, 32)
                ).decode()
                salt_b64 = base64.b64encode(salt).decode()

                if user is None:
                    conn.execute(
                        'INSERT INTO "Users" '
                        '("Identifier", "Username", "Password", "Salt", "Iterations") '
                        'VALUES (?, ?, ?, ?, ?)',
                        (str(uuid.uuid4()), username, password_hash, salt_b64, iterations),
                    )
                else:
                    conn.execute(
                        'UPDATE "Users" SET "Username" = ?, "Password" = ?, '
                        '"Salt" = ?, "Iterations" = ? WHERE "Id" = ?',
                        (username, password_hash, salt_b64, iterations, user_id),
                    )
                return True
        except sqlite3.OperationalError:
            if time.monotonic() >= deadline:
                raise
            time.sleep(0.5)


def main(argv: list[str] | None = None) -> None:
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 3:
        print("usage: servarr-provision-admin-auth DB PASSWORD_FILE USERNAME", file=sys.stderr)
        sys.exit(2)
    database, password_file, username = args
    provision(database, password_file, username)


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(f"servarr-provision-admin-auth: {error}", file=sys.stderr)
        sys.exit(1)
