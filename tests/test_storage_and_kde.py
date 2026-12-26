"""Unit tests for KdeIntegration parsers and voice_sounds cache cleanup safety."""

import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parent.parent
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from backend import voice_sounds
from backend.kde_integration import KdeIntegration


class KdeAndStorageTests(unittest.TestCase):
    def test_parse_kdeconnect_output(self) -> None:
        sample = "- abc123: Pixel de Juan\nxyz789 MiTablet\n0 dispositivos encontrados\n"
        devs = KdeIntegration.parse_kdeconnect_output(sample)
        self.assertEqual(devs, [
            {"id": "abc123", "name": "Pixel de Juan"},
            {"id": "xyz789", "name": "MiTablet"},
        ])

    def test_clear_tts_cache_and_preserve_active_whisper(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            cache = root / "tts_cache"
            cache.mkdir()
            (cache / "a.wav").write_bytes(b"0" * 2048)
            (cache / "b.wav").write_bytes(b"0" * 4096)

            wdir = root / "whisper_models"
            active = wdir / "models--Systran--faster-whisper-small"
            unused = wdir / "models--Systran--faster-whisper-base"
            blobs = wdir / "blobs"
            active.mkdir(parents=True)
            unused.mkdir(parents=True)
            blobs.mkdir(parents=True)
            blob_unused = blobs / "unused_blob"
            blob_unused.write_bytes(b"1" * 4096)
            (unused / "model.bin").symlink_to(blob_unused)
            (active / "config.json").write_text("{}", encoding="utf-8")

            with (
                patch.object(voice_sounds, "TTS_CACHE_DIR", cache),
                patch.object(voice_sounds, "WHISPER_MODELS_DIR", wdir),
                patch.object(voice_sounds, "TTS_MODELS_DIR", root / "tts_models"),
                patch.object(voice_sounds, "VOSK_MODELS_DIR", root / "models"),
                patch.object(voice_sounds, "CAPTURES_DIR", root / "captures"),
            ):
                stats = voice_sounds.get_storage_stats("small")
                self.assertEqual(stats["ttsCacheFiles"], 2)
                self.assertEqual(stats["unusedWhisperCount"], 1)

                del_wav, _ = voice_sounds.clear_tts_cache()
                self.assertEqual(del_wav, 2)
                self.assertEqual(list(cache.glob("*.wav")), [])

                del_w, _ = voice_sounds.delete_unused_whisper_models("small")
                self.assertEqual(del_w, 1)
                self.assertTrue(active.is_dir())
                self.assertFalse(unused.exists())
                self.assertFalse(blob_unused.exists())


if __name__ == "__main__":
    unittest.main()
