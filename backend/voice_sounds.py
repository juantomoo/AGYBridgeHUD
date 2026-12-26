"""Synthesizes clean, subtle WAV chimes and handles non-blocking playback and optional TTS."""

from __future__ import annotations

import hashlib
import math
import os
import shutil
import struct
import subprocess
import threading
import urllib.request
import wave
from pathlib import Path


SOUNDS_DIR = Path.home() / ".local" / "share" / "agy-bridge-hud" / "sounds"
TTS_MODELS_DIR = Path.home() / ".local" / "share" / "agy-bridge-hud" / "tts_models"
TTS_CACHE_DIR = Path.home() / ".local" / "share" / "agy-bridge-hud" / "tts_cache"
VOSK_MODELS_DIR = Path.home() / ".local" / "share" / "agy-bridge-hud" / "models"
WHISPER_MODELS_DIR = Path.home() / ".local" / "share" / "agy-bridge-hud" / "whisper_models"
CAPTURES_DIR = Path.home() / ".local" / "share" / "agy-bridge-hud" / "captures"
DEFAULT_TTS_VOICE = "piper:es_MX-laura-high"
SAMPLE_RATE = 22050

PIPER_VOICES: dict[str, dict[str, str]] = {
    "piper:es_MX-laura-high": {
        "label": "Laura (MX)",
        "file": "es_MX-laura-high",
        "onnx_url": "https://huggingface.co/HirCoir/Piper-TTS-Laura/resolve/main/es_MX-laura-high.onnx",
        "json_url": "https://huggingface.co/HirCoir/Piper-TTS-Laura/resolve/main/es_MX-laura-high.onnx.json",
    },
    "piper:es_MX-claude-high": {
        "label": "Claude (MX)",
        "file": "es_MX-claude-high",
        "onnx_url": "https://huggingface.co/rhasspy/piper-voices/resolve/main/es/es_MX/claude/high/es_MX-claude-high.onnx",
        "json_url": "https://huggingface.co/rhasspy/piper-voices/resolve/main/es/es_MX/claude/high/es_MX-claude-high.onnx.json",
    },
    "piper:es_AR-daniela-high": {
        "label": "Daniela (AR)",
        "file": "es_AR-daniela-high",
        "onnx_url": "https://huggingface.co/rhasspy/piper-voices/resolve/main/es/es_AR/daniela/high/es_AR-daniela-high.onnx",
        "json_url": "https://huggingface.co/rhasspy/piper-voices/resolve/main/es/es_AR/daniela/high/es_AR-daniela-high.onnx.json",
    },
}

_speak_lock = threading.Lock()
_speak_gen = 0
_active_proc: subprocess.Popen | None = None
_download_lock = threading.Lock()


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


def is_piper_model_ready(voice_id: str) -> bool:
    meta = PIPER_VOICES.get(voice_id)
    if not meta:
        return False
    base = TTS_MODELS_DIR / meta["file"]
    return base.with_suffix(".onnx").is_file() and base.with_suffix(".onnx.json").is_file()


def _download_file(url: str, dest: Path) -> None:
    tmp = dest.with_suffix(dest.suffix + ".part")
    req = urllib.request.Request(url, headers={"User-Agent": "AGYBridgeHUD/3.0"})
    with urllib.request.urlopen(req, timeout=120) as resp, tmp.open("wb") as fh:
        shutil.copyfileobj(resp, fh)
    os.replace(tmp, dest)


def ensure_piper_model(voice_id: str, on_status=None) -> Path | None:
    meta = PIPER_VOICES.get(voice_id)
    if not meta:
        return None
    onnx_path = TTS_MODELS_DIR / f"{meta['file']}.onnx"
    json_path = TTS_MODELS_DIR / f"{meta['file']}.onnx.json"
    if onnx_path.is_file() and json_path.is_file():
        return onnx_path
    with _download_lock:
        if onnx_path.is_file() and json_path.is_file():
            return onnx_path
        TTS_MODELS_DIR.mkdir(parents=True, exist_ok=True)
        try:
            _download_file(meta["json_url"], json_path)
            _download_file(meta["onnx_url"], onnx_path)
            if on_status:
                on_status("ok", f"Voz {meta['label']} lista (offline)")
            return onnx_path
        except Exception as exc:
            for p in (onnx_path.with_suffix(".onnx.part"), json_path.with_suffix(".json.part")):
                if p.exists():
                    p.unlink(missing_ok=True)
            if on_status:
                on_status("error", f"No se pudo descargar {meta['label']}: {exc}")
            return None


def _prune_tts_cache(max_files: int = 80) -> None:
    try:
        files = sorted(TTS_CACHE_DIR.glob("*.wav"), key=lambda p: p.stat().st_mtime, reverse=True)
        for stale in files[max_files:]:
            stale.unlink(missing_ok=True)
    except OSError:
        pass


def _resolve_piper_model(voice_id: str, on_status=None) -> Path | None:
    target = voice_id if voice_id in PIPER_VOICES else DEFAULT_TTS_VOICE
    path = ensure_piper_model(target, on_status=on_status)
    if path is not None:
        return path
    for fallback_id in PIPER_VOICES:
        if fallback_id != target and is_piper_model_ready(fallback_id):
            return TTS_MODELS_DIR / f"{PIPER_VOICES[fallback_id]['file']}.onnx"
    return None


def _synthesize_piper_wav(text: str, model_path: Path, length_scale: float = 1.0) -> Path | None:
    TTS_CACHE_DIR.mkdir(parents=True, exist_ok=True)
    key = hashlib.sha256(f"{model_path.name}|{length_scale:.2f}|{text}".encode("utf-8")).hexdigest()[:20]
    cached = TTS_CACHE_DIR / f"{key}.wav"
    if cached.is_file() and cached.stat().st_size > 256:
        try:
            os.utime(cached, None)
        except OSError:
            pass
        return cached

    try:
        from piper_tts import PiperVoice, SynthesisConfig

        voice = PiperVoice.load(str(model_path))
        tmp = cached.with_suffix(".tmp")
        with wave.open(str(tmp), "wb") as wf:
            voice.synthesize_wav(
                text,
                wf,
                syn_config=SynthesisConfig(length_scale=length_scale, volume=0.88),
            )
        os.replace(tmp, cached)
        _prune_tts_cache()
        return cached
    except Exception:
        tmp = cached.with_suffix(".tmp")
        if tmp.exists():
            tmp.unlink(missing_ok=True)
        return None


def _run_managed_proc(cmd: list[str], gen: int, timeout: float = 25.0) -> None:
    global _active_proc
    with _speak_lock:
        if gen != _speak_gen:
            return
        proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        _active_proc = proc
    try:
        proc.wait(timeout=timeout)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait(timeout=2.0)
    finally:
        with _speak_lock:
            if _active_proc is proc:
                _active_proc = None


def stop_speaking() -> bool:
    """Immediately stops active TTS playback (supports barge-in and manual silence)."""
    global _speak_gen, _active_proc
    with _speak_lock:
        _speak_gen += 1
        prev = _active_proc
        _active_proc = None
    if prev is not None and prev.poll() is None:
        try:
            prev.terminate()
            return True
        except OSError:
            pass
    return False


def _dir_size_bytes(path: Path) -> tuple[int, int]:
    """Returns (total_bytes, file_count) under path, ignoring missing entries."""
    if not path.exists():
        return 0, 0
    total = 0
    count = 0
    try:
        for item in path.rglob("*"):
            if item.is_file() and not item.is_symlink():
                try:
                    total += item.stat().st_size
                    count += 1
                except OSError:
                    continue
    except OSError:
        pass
    return total, count


def get_storage_stats(active_whisper_model: str = "small") -> dict:
    """Summarizes disk footprint of voice models, TTS cache, and captures."""
    vosk_b, _ = _dir_size_bytes(VOSK_MODELS_DIR)
    tts_m_b, tts_m_n = _dir_size_bytes(TTS_MODELS_DIR)
    tts_c_b, tts_c_n = _dir_size_bytes(TTS_CACHE_DIR)
    cap_b, cap_n = _dir_size_bytes(CAPTURES_DIR)

    whisper_models: list[dict] = []
    whisper_total = 0
    active_needle = f"faster-whisper-{(active_whisper_model or 'small').strip().lower()}"
    if WHISPER_MODELS_DIR.is_dir():
        for child in sorted(WHISPER_MODELS_DIR.iterdir()):
            if child.is_dir() and child.name.startswith("models--"):
                sz, _ = _dir_size_bytes(child)
                whisper_total += sz
                is_active = active_needle in child.name.lower()
                whisper_models.append({
                    "name": child.name,
                    "label": child.name.replace("models--Systran--", "").replace("models--", ""),
                    "mb": round(sz / (1024 * 1024), 1),
                    "active": is_active,
                })
        # Also include shared blobs directory if HuggingFace cache stores real payloads there.
        blobs_dir = WHISPER_MODELS_DIR / "blobs"
        if blobs_dir.is_dir():
            blobs_b, _ = _dir_size_bytes(blobs_dir)
            whisper_total += blobs_b

    unused_whisper = [m for m in whisper_models if not m["active"]]
    return {
        "voskMb": round(vosk_b / (1024 * 1024), 1),
        "ttsModelsMb": round(tts_m_b / (1024 * 1024), 1),
        "ttsModelsCount": tts_m_n,
        "ttsCacheMb": round(tts_c_b / (1024 * 1024), 1),
        "ttsCacheFiles": tts_c_n,
        "capturesMb": round(cap_b / (1024 * 1024), 1),
        "capturesFiles": cap_n,
        "whisperMb": round(whisper_total / (1024 * 1024), 1),
        "whisperModels": whisper_models,
        "unusedWhisperCount": len(unused_whisper),
        "totalMb": round((vosk_b + tts_m_b + tts_c_b + cap_b + whisper_total) / (1024 * 1024), 1),
    }


def clear_tts_cache() -> tuple[int, float]:
    """Removes cached synthesized Piper WAV files. Returns (deleted_files, freed_mb)."""
    deleted = 0
    freed = 0
    if not TTS_CACHE_DIR.is_dir():
        return 0, 0.0
    base = TTS_CACHE_DIR.resolve()
    for wav in list(base.glob("*.wav")):
        try:
            if wav.resolve().parent == base:
                freed += wav.stat().st_size
                wav.unlink()
                deleted += 1
        except OSError:
            continue
    return deleted, round(freed / (1024 * 1024), 1)


def delete_unused_whisper_models(active_whisper_model: str = "small") -> tuple[int, float]:
    """Deletes unused Whisper model directories strictly inside WHISPER_MODELS_DIR."""
    if not WHISPER_MODELS_DIR.is_dir():
        return 0, 0.0
    root = WHISPER_MODELS_DIR.resolve()
    active_needle = f"faster-whisper-{(active_whisper_model or 'small').strip().lower()}"
    deleted = 0
    freed = 0
    for child in list(root.iterdir()):
        if not child.is_dir() or not child.name.startswith("models--"):
            continue
        if active_needle in child.name.lower():
            continue
        resolved = child.resolve()
        if resolved.parent != root:
            continue
        # Remove referenced blobs in cache if exclusively linked under snapshots.
        referenced_blobs: set[Path] = set()
        for entry in resolved.rglob("*"):
            if entry.is_symlink():
                try:
                    target = entry.resolve()
                    if target.is_file() and str(target).startswith(str(root / "blobs")):
                        referenced_blobs.add(target)
                except OSError:
                    continue
        sz, _ = _dir_size_bytes(resolved)
        try:
            shutil.rmtree(resolved)
            deleted += 1
            freed += sz
        except OSError:
            continue
        # Check whether any remaining model still links each blob.
        still_used: set[Path] = set()
        for other in root.iterdir():
            if other.is_dir() and other.name.startswith("models--"):
                for entry in other.rglob("*"):
                    if entry.is_symlink():
                        try:
                            still_used.add(entry.resolve())
                        except OSError:
                            continue
        for blob in referenced_blobs - still_used:
            try:
                if blob.is_file() and blob.parent == (root / "blobs"):
                    freed += blob.stat().st_size
                    blob.unlink()
            except OSError:
                continue
    return deleted, round(freed / (1024 * 1024), 1)


def speak_text(
    text: str,
    voice: str = DEFAULT_TTS_VOICE,
    rate: int = 158,
    pitch: int = 56,
    on_done=None,
    on_status=None,
) -> None:
    """Speaks concise text asynchronously via Piper neural TTS (0% idle RAM/CPU), falling back to espeak-ng."""
    global _speak_gen, _active_proc
    clean = (text or "").strip()[:360]
    if not clean:
        if on_done:
            on_done()
        return

    with _speak_lock:
        _speak_gen += 1
        my_gen = _speak_gen
        prev = _active_proc
        _active_proc = None
    if prev is not None and prev.poll() is None:
        try:
            prev.terminate()
        except OSError:
            pass

    def _run() -> None:
        try:
            player = _pick_player()
            if player is not None and (voice.startswith("piper:") or any(is_piper_model_ready(v) for v in PIPER_VOICES)):
                model_path = _resolve_piper_model(voice, on_status=on_status)
                if my_gen != _speak_gen:
                    return
                if model_path is not None:
                    length_scale = max(0.80, min(1.25, 158.0 / max(110.0, float(rate))))
                    wav_path = _synthesize_piper_wav(clean, model_path, length_scale=length_scale)
                    if my_gen != _speak_gen:
                        return
                    if wav_path is not None:
                        _run_managed_proc([*player, str(wav_path)], my_gen, timeout=25.0)
                        return

            if shutil.which("espeak-ng") and my_gen == _speak_gen:
                es_voice = "es-419+f3" if voice.startswith("piper:") else voice
                _run_managed_proc(
                    [
                        "espeak-ng",
                        "-v", es_voice,
                        "-s", str(max(110, min(260, int(rate)))),
                        "-p", str(max(20, min(95, int(pitch)))),
                        clean,
                    ],
                    my_gen,
                    timeout=20.0,
                )
        except Exception:
            pass
        finally:
            if on_done and my_gen == _speak_gen:
                on_done()

    threading.Thread(target=_run, daemon=True).start()
