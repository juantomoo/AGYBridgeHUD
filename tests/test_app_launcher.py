"""Unit tests for AppLauncher category mapping and desktop Exec cleanup."""

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from backend.app_launcher import _fold, _map_category, _strip_field_codes


class AppLauncherTests(unittest.TestCase):
    def test_strip_field_codes_and_flatpak_placeholders(self) -> None:
        self.assertEqual(_strip_field_codes("/usr/bin/firefox %u"), ["/usr/bin/firefox"])
        self.assertEqual(
            _strip_field_codes("flatpak run --file-forwarding md.obsidian.Obsidian @@u %U @@"),
            ["flatpak", "run", "--file-forwarding", "md.obsidian.Obsidian"],
        )
        self.assertEqual(_strip_field_codes("env FOO=1 myapp %F"), ["env", "FOO=1", "myapp"])

    def test_map_category(self) -> None:
        self.assertEqual(_map_category("Development;IDE;"), "Desarrollo")
        self.assertEqual(_map_category("AudioVideo;Player;Music;"), "Multimedia")
        self.assertEqual(_map_category("Graphics;2DGraphics;"), "Gráficos")
        self.assertEqual(_map_category("UnknownCategory;"), "Otros")

    def test_fold_accents(self) -> None:
        self.assertEqual(_fold("Gráficos & Código"), "graficos & codigo")


if __name__ == "__main__":
    unittest.main()
