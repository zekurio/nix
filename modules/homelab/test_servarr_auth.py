from contextlib import closing
import importlib.util
from pathlib import Path
import shutil
import sqlite3
import tempfile
import unittest


spec = importlib.util.spec_from_file_location(
    "servarr_auth", Path(__file__).with_name("servarr_auth.py")
)
auth = importlib.util.module_from_spec(spec)
spec.loader.exec_module(auth)


SCHEMA = """
CREATE TABLE "Users" (
    "Id" INTEGER PRIMARY KEY AUTOINCREMENT,
    "Identifier" TEXT NOT NULL,
    "Username" TEXT NOT NULL,
    "Password" TEXT NOT NULL,
    "Salt" TEXT,
    "Iterations" INTEGER
);
"""


class ServarrAuthTests(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.dir, True)
        self.db = self.dir / "servarr.db"
        self.pw = self.dir / "password"
        self.pw.write_bytes(b"hunter2\r\n")
        with closing(sqlite3.connect(self.db)) as conn, conn:
            conn.executescript(SCHEMA)

    def test_inserts_then_skips_when_unchanged(self):
        self.assertTrue(auth.provision(str(self.db), str(self.pw), "zekurio", timeout_s=5))
        self.assertFalse(auth.provision(str(self.db), str(self.pw), "zekurio", timeout_s=5))

    def test_updates_changed_password_and_recovers_corrupt_salt(self):
        auth.provision(str(self.db), str(self.pw), "zekurio", timeout_s=5)
        self.pw.write_bytes(b"new-secret\n")
        self.assertTrue(auth.provision(str(self.db), str(self.pw), "zekurio", timeout_s=5))
        self.assertFalse(auth.provision(str(self.db), str(self.pw), "zekurio", timeout_s=5))

        with closing(sqlite3.connect(self.db)) as conn, conn:
            conn.execute('UPDATE "Users" SET "Salt" = "!!!not-base64!!!"')
        self.assertTrue(auth.provision(str(self.db), str(self.pw), "zekurio", timeout_s=5))

    def test_rejects_empty_password(self):
        self.pw.write_bytes(b"\r\n")
        with self.assertRaises(ValueError):
            auth.provision(str(self.db), str(self.pw), "zekurio", timeout_s=5)


if __name__ == "__main__":
    unittest.main()
