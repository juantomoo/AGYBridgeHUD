"""Unit tests for AgyRunner critical-action guard patterns."""

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from backend.agy_runner import AgyRunner


class AgyRunnerCriticalTests(unittest.TestCase):
    def test_detects_destructive_commands(self) -> None:
        dangerous = [
            "ejecuta rm -rf /tmp/algo",
            "formatea con mkfs.ext4 /dev/sdb1",
            "apaga el pc con shutdown now",
            "corre systemctl disable pipewire",
            "haz git push --force origin main",
            "git reset --hard HEAD~3",
            "DROP TABLE usuarios;",
            "dnf remove python3-pyqt6",
        ]
        for prompt in dangerous:
            reason = AgyRunner.detect_critical_action(prompt)
            self.assertTrue(bool(reason), f"Debió marcar como crítico: {prompt}")

    def test_allows_safe_commands(self) -> None:
        safe = [
            "revisa git status",
            "resume el README.md",
            "lista los archivos en src",
            "crea un archivo de prueba unitaria",
        ]
        for prompt in safe:
            reason = AgyRunner.detect_critical_action(prompt)
            self.assertEqual(reason, "", f"No debió marcar como crítico: {prompt} ({reason})")


if __name__ == "__main__":
    unittest.main()
