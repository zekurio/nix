import importlib.util
from pathlib import Path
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
        self.config = self.dir / "config.toml"

    def run_sync(self):
        sync.main([
            "--config", str(self.config),
            "--settings", '{"check_for_update_on_startup": false}',
        ])
        return tomllib.loads(self.config.read_text())

    def test_merges_settings_and_keeps_codex_state(self):
        self.config.write_text('model = "gpt-6.2-sol"\n[projects."/x"]\ntrust_level = "trusted"\n')
        config = self.run_sync()
        self.assertFalse(config["check_for_update_on_startup"])
        self.assertEqual(config["model"], "gpt-6.2-sol")
        self.assertEqual(config["projects"]["/x"]["trust_level"], "trusted")

    def test_creates_missing_config(self):
        config = self.run_sync()
        self.assertEqual(config, {"check_for_update_on_startup": False})


if __name__ == "__main__":
    unittest.main()
