"""Synthesizes clean, subtle WAV chimes and handles non-blocking playback and optional TTS."""

from __future__ import annotations

import math
import shutil
import struct
import subprocess
import threading
import wave
from pathlib import Path


SOUNDS_DIR = Path.home() / ".local" / "share" / "agy-bridge-hud" / "sounds"
SAMPLE_RATE = 22050


def _synth_chime(path: Path, notes: list[tuple[float, float, float]], gain: float = 0.24) -> None:
    """Writes a soft sine-harmonic chime WAV file. Each note is (freq_hz, start_s, dur_s)."""
    total_s = max(start + dur for _, start, dur in notes) + 0.08
    n_samples = int(total_s * SAMPLE_RATE)
    buf = [0.0] * n_samples
    for freq, start, dur in notes:
        i0 = int(start * SAMPLE_RATE)
        n = int(dur * SAMPLE_RATE)
        for j in range(n):
            idx = i0 + j
            if idx >= n_samples:
                break
            t = j / SAMPLE_RATE
            env = math.sin(math.pi * min(1.0, j / max(1, int(0.015 * SAMPLE_RATE))) * 0.5)
            decay = math.exp(-5.0 * t / max(0.05, dur))
            # Soft fundamental + gentle octave harmonic for a clean sci-fi tone.
            val = math.sin(2.0 * math.pi * freq * t) * 0.8 + math.sin(4.0 * math.pi * freq * t) * 0.2
            buf[idx] += val * env * decay * gain

    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for sample in buf:
            clamped = max(-0.98, min(0.98, sample))
            frames.extend(struct.pack("<h", int(clamped * 32767)))
        wf.writeframes(frames)


def ensure_sounds() -> dict[str, Path]:
    paths = {
        "wake": SOUNDS_DIR / "wake.wav",
        "done": SOUNDS_DIR / "done.wav",
        "cancel": SOUNDS_DIR / "cancel.wav",
        "error": SOUNDS_DIR / "error.wav",
    }
    if not paths["wake"].exists():
        # Warm ascending sci-fi triad (C5 -> E5 -> G5)
        _synth_chime(paths["wake"], [(523.25, 0.0, 0.14), (659.25, 0.075, 0.16), (783.99, 0.15, 0.22)], gain=0.22)
    if not paths["done"].exists():
        # Crisp two-note confirmation (E5 -> A5)
        _synth_chime(paths["done"], [(659.25, 0.0, 0.12), (880.0, 0.08, 0.18)], gain=0.18)
    if not paths["cancel"].exists():
        # Soft descending tone
        _synth_chime(paths["cancel"], [(523.25, 0.0, 0.11), (392.0, 0.08, 0.16)], gain=0.16)
    if not paths["error"].exists():
        # Low double pulse
        _synth_chime(paths["error"], [(311.13, 0.0, 0.11), (261.63, 0.13, 0.18)], gain=0.20)
    return paths


def _pick_player() -> list[str] | None:
    if shutil.which("pw-play"):
        return ["pw-play"]
    if shutil.which("paplay"):
        return ["paplay"]
    if shutil.which("aplay"):
        return ["aplay", "-q"]
    return None


def play_sound(kind: str, blocking: bool = False) -> None:
    paths = ensure_sounds()
    target = paths.get(kind)
    player = _pick_player()
    if target is None or player is None:
        return

    def _run() -> None:
        try:
            subprocess.run([*player, str(target)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3.0, check=False)
        except Exception:
            pass

    if blocking:
        _run()
    else:
        threading.Thread(target=_run, daemon=True).start()


def speak_text(text: str, voice: str = "es-419+f3", rate: int = 158, pitch: int = 56, on_done=None) -> None:
    """Speaks concise text asynchronously via espeak-ng (optional zero-RAM TTS)."""
    clean = (text or "").strip()
    if not clean or not shutil.which("espeak-ng"):
        if on_done:
            on_done()
        return

    def _run() -> None:
        try:
            subprocess.run(
                [
                    "espeak-ng",
                    "-v", voice,
                    "-s", str(max(110, min(260, int(rate)))),
                    "-p", str(max(20, min(95, int(pitch)))),
                    clean[:320],
                ],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=20.0,
                check=False,
            )
        except Exception:
            pass
        finally:
            if on_done:
                on_done()

    threading.Thread(target=_run, daemon=True).start()
