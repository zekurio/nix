import importlib.util
from pathlib import Path
import shutil
import stat
import tempfile
import tomllib
import unittest


spec = importlib.util.spec_from_file_location(
    "codex_config", Path(__file__).with_name("codex-config.py")
)
sync = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sync)


class Main(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.dir, True)
        self.config = self.dir / "config.toml"

    def run_sync(self, settings='{"check_for_update_on_startup": false}'):
        sync.main([
            "--config", str(self.config),
            "--settings", settings,
        ])
        return tomllib.loads(self.config.read_text())

    def test_merges_settings_and_keeps_codex_state(self):
        self.config.write_text('model = "gpt-6.2-sol"\n[projects."/x"]\ntrust_level = "trusted"\n')
        config = self.run_sync()
        self.assertFalse(config["check_for_update_on_startup"])
        self.assertEqual(config["model"], "gpt-6.2-sol")
        self.assertEqual(config["projects"]["/x"]["trust_level"], "trusted")

    def test_creates_missing_config_with_0600_perms(self):
        config = self.run_sync()
        self.assertEqual(config, {"check_for_update_on_startup": False})
        self.assertEqual(stat.S_IMODE(self.config.stat().st_mode), 0o600)

    def test_deep_merges_nested_tables_and_skips_noop_writes(self):
        self.config.write_text('# comment\ncheck_for_update_on_startup = false\n[nested]\na = 1\n')
        self.run_sync('{"check_for_update_on_startup": false}')
        # Unchanged config must not rewrite, preserving the comment.
        self.assertIn("# comment", self.config.read_text())

        config = self.run_sync('{"nested": {"b": 2}}')
        self.assertEqual(config["nested"], {"a": 1, "b": 2})


if __name__ == "__main__":
    unittest.main()
