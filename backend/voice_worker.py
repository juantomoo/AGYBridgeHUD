#!/usr/bin/env python3
"""Ultra-lightweight standalone Vosk + PipeWire wake-word and command worker.

Reads JSON commands on stdin and emits NDJSON events on stdout:
  {"event": "state", "state": "loading|listening|awake|processing|error", "detail": "..."}
  {"event": "level", "rms": 123}
  {"event": "wake", "matched": "hola chis cua"}
  {"event": "partial", "text": "..."}
  {"event": "command", "text": "..."}
  {"event": "error", "message": "..."}
"""

from __future__ import annotations

import gc
import json
import os
import queue
import signal
import subprocess
import sys
import threading
import time
from collections import deque
from pathlib import Path

import numpy as np

# Ensure sibling imports work when run as a standalone script.
ROOT_DIR = Path(__file__).resolve().parent.parent
if str(ROOT_DIR) not in sys.path:
    sys.path.insert(0, str(ROOT_DIR))

from backend.voice_router import build_wake_grammar, match_wake_grammar  # noqa: E402


SAMPLE_RATE = 16000
CHUNK_MS = 100
CHUNK_BYTES = int(SAMPLE_RATE * 2 * CHUNK_MS / 1000)  # 3200 bytes (100 ms s16le mono)


def emit(payload: dict) -> None:
    sys.stdout.write(json.dumps(payload, ensure_ascii=False) + "\n")
    sys.stdout.flush()


WHISPER_DIR = Path.home() / ".local" / "share" / "agy-bridge-hud" / "whisper_models"


def calc_rms(raw: bytes) -> int:
    if not raw or len(raw) < 2:
        return 0
    arr = np.frombuffer(raw, dtype=np.int16)
    if arr.size == 0:
        return 0
    return int(np.sqrt(np.mean(arr.astype(np.float32) ** 2)))


class _WhisperCache:
    """Keeps faster-whisper warm in RAM for a configurable TTL, then frees it automatically."""

    def __init__(self, keep_alive_sec: float = 180.0) -> None:
        self._lock = threading.Lock()
        self._model = None
        self._model_name = ""
        self._last_used = 0.0
        self._keep_alive_sec = max(0.0, float(keep_alive_sec))

    def set_ttl(self, sec: float) -> None:
        with self._lock:
            self._keep_alive_sec = max(0.0, float(sec))

    def transcribe(self, raw_pcm: bytes, model_name: str, initial_prompt: str) -> str:
        if len(raw_pcm) < SAMPLE_RATE or not WHISPER_DIR.is_dir():
            return ""
        try:
            with self._lock:
                if self._model is None or self._model_name != model_name:
                    from faster_whisper import WhisperModel

                    self._model = None
                    gc.collect()
                    self._model = WhisperModel(
                        model_name,
                        device="cpu",
                        compute_type="int8",
                        download_root=str(WHISPER_DIR),
                        cpu_threads=4,
                        local_files_only=True,
                    )
                    self._model_name = model_name
                wm = self._model
                self._last_used = time.monotonic()

                audio = np.frombuffer(raw_pcm, dtype=np.int16).astype(np.float32) / 32768.0
                segs, _ = wm.transcribe(
                    audio,
                    language="es",
                    beam_size=1,
                    initial_prompt=initial_prompt or None,
                    condition_on_previous_text=False,
                )
                text = " ".join(s.text.strip() for s in segs).strip()
                self._last_used = time.monotonic()
                if self._keep_alive_sec <= 0.0:
                    self._model = None
                    self._model_name = ""
                    gc.collect()
                return text
        except Exception:
            return ""

    def evict_if_idle(self) -> bool:
        with self._lock:
            if self._model is None or self._keep_alive_sec <= 0.0:
                return False
            if (time.monotonic() - self._last_used) >= self._keep_alive_sec:
                self._model = None
                self._model_name = ""
                gc.collect()
                return True
            return False

    def clear(self) -> None:
        with self._lock:
            self._model = None
            self._model_name = ""
            gc.collect()


_whisper_cache = _WhisperCache()


def main() -> int:
    cfg = json.loads(sys.argv[1]) if len(sys.argv) > 1 else {}
    model_path = os.path.expanduser(str(cfg.get("modelPath", "~/.local/share/agy-bridge-hud/models/vosk-model-small-es-0.42")))
    assistant_name = str(cfg.get("assistantName", "Xisqua"))
    wake_phrases = list(cfg.get("wakePhrases", []))
    greeting_words = list(cfg.get("greetingWords", ["hola", "oye"]))
    vad_threshold = max(80, int(cfg.get("vadThreshold", 480)))
    silence_timeout = max(0.7, float(cfg.get("silenceTimeoutSec", 1.3)))
    command_max_sec = max(4.0, float(cfg.get("commandMaxSec", 12.0)))
    command_engine = str(cfg.get("commandEngine", "whisper")).lower()
    whisper_model = str(cfg.get("whisperModel", "small"))
    whisper_prompt = str(cfg.get("whisperPrompt", ""))
    whisper_keep_alive = float(cfg.get("whisperKeepAliveSec", 180.0))
    barge_in_enabled = bool(cfg.get("bargeInEnabled", False))
    _whisper_cache.set_ttl(whisper_keep_alive)

    if not os.path.isdir(model_path):
        emit({"event": "error", "message": f"Modelo Vosk no encontrado en {model_path}"})
        return 2

    emit({"event": "state", "state": "loading", "detail": "Cargando modelo ligero de voz..."})

    try:
        from vosk import KaldiRecognizer, Model, SetLogLevel
        SetLogLevel(-1)
        model = Model(model_path)
    except Exception as exc:
        emit({"event": "error", "message": f"No se pudo cargar Vosk: {exc}"})
        return 3

    grammar_list = build_wake_grammar(assistant_name, wake_phrases, greeting_words)
    wake_rec = KaldiRecognizer(model, SAMPLE_RATE, json.dumps(grammar_list, ensure_ascii=False))
    cmd_rec = KaldiRecognizer(model, SAMPLE_RATE)

    cmd_q: queue.Queue[dict] = queue.Queue()
    stop_flag = threading.Event()

    def stdin_reader() -> None:
        for line in sys.stdin:
            raw = line.strip()
            if not raw:
                continue
            try:
                msg = json.loads(raw)
                cmd_q.put(msg)
                if msg.get("cmd") == "stop":
                    stop_flag.set()
                    break
            except json.JSONDecodeError:
                continue

    threading.Thread(target=stdin_reader, daemon=True).start()

    def handle_sig(_signum, _frame) -> None:
        stop_flag.set()

    signal.signal(signal.SIGTERM, handle_sig)
    signal.signal(signal.SIGINT, handle_sig)

    try:
        # Must use `pw-cat --record --raw`! `pw-record ... -` outputs Sun .au BIG-ENDIAN audio!
        rec_cmd = ["pw-cat", "--record", "--raw", "--rate", str(SAMPLE_RATE), "--channels", "1", "--format", "s16", "-"]
        rec_proc = subprocess.Popen(
            rec_cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
        )
    except FileNotFoundError:
        try:
            rec_proc = subprocess.Popen(
                ["arecord", "-q", "-f", "S16_LE", "-r", str(SAMPLE_RATE), "-c", "1", "-t", "raw"],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
            )
        except FileNotFoundError:
            emit({"event": "error", "message": "No se encontró pw-cat ni arecord en el sistema"})
            return 4

    mode = "idle"  # idle | awake | transcribing | paused
    pre_roll: deque[bytes] = deque(maxlen=6)  # 600ms audio pre-roll so onset 'hola' isn't clipped
    awake_pre: deque[bytes] = deque(maxlen=4)  # 400ms pre-roll inside awake mode
    awake_pcm: list[bytes] = []
    in_speech = False
    is_followup = False
    followup_wait_sec = 5.5
    barge_streak = 0
    last_speech_ts = 0.0
    awake_start_ts = 0.0
    ignore_until_ts = 0.0
    last_partial = ""
    last_level_ts = 0.0
    last_evict_ts = 0.0
    wake_active_until = 0.0
    emit_lock = threading.Lock()
    result_q: queue.Queue[str] = queue.Queue()

    def safe_emit(payload: dict) -> None:
        with emit_lock:
            emit(payload)

    safe_emit({"event": "state", "state": "listening", "detail": f"Esperando «Hola {assistant_name}»"})

    def enter_awake(reason: str, quiet: bool = False, wait_sec: float = 5.5) -> None:
        nonlocal mode, in_speech, is_followup, followup_wait_sec, barge_streak, last_speech_ts, awake_start_ts, ignore_until_ts, last_partial
        mode = "awake"
        in_speech = False
        is_followup = quiet
        followup_wait_sec = max(2.5, float(wait_sec))
        barge_streak = 0
        now = time.monotonic()
        awake_start_ts = now
        last_speech_ts = now
        # Brief guard prevents activation chime / speaker tail from entering transcription.
        ignore_until_ts = now + (0.25 if quiet else 0.45)
        last_partial = ""
        awake_pre.clear()
        awake_pcm.clear()
        cmd_rec.Reset()
        wake_rec.Reset()
        if not quiet:
            safe_emit({"event": "wake", "matched": reason})
        safe_emit({"event": "state", "state": "awake", "detail": "Seguimiento activo..." if quiet else "Te escucho..."})

    def _emit_final_command(text: str, silent_if_empty: bool = False) -> None:
        nonlocal mode, in_speech, is_followup, last_partial, ignore_until_ts
        clean = (text or "").strip()
        mode = "idle"
        in_speech = False
        is_followup = False
        last_partial = ""
        pre_roll.clear()
        awake_pre.clear()
        awake_pcm.clear()
        wake_rec.Reset()
        cmd_rec.Reset()
        ignore_until_ts = time.monotonic() + 0.35
        if clean or not silent_if_empty:
            safe_emit({"event": "command", "text": clean})
        safe_emit({"event": "state", "state": "listening", "detail": f"Esperando «Hola {assistant_name}»"})

    def finish_awake(vosk_text: str) -> None:
        nonlocal mode
        raw_audio = b"".join(awake_pcm)
        was_followup = is_followup
        awake_pcm.clear()
        awake_pre.clear()
        if was_followup and len(raw_audio) < SAMPLE_RATE and not (vosk_text or "").strip():
            _emit_final_command("", silent_if_empty=True)
            return
        if command_engine == "whisper" and raw_audio and len(raw_audio) >= SAMPLE_RATE and WHISPER_DIR.is_dir():
            mode = "transcribing"
            safe_emit({"event": "state", "state": "processing", "detail": "Transcribiendo con precisión..."})

            def _worker(pcm: bytes, fallback: str) -> None:
                txt = _whisper_cache.transcribe(pcm, whisper_model, whisper_prompt)
                result_q.put(txt or fallback)

            threading.Thread(target=_worker, args=(raw_audio, vosk_text), daemon=True).start()
            return
        _emit_final_command(vosk_text, silent_if_empty=was_followup)

    try:
        stdout = rec_proc.stdout
        assert stdout is not None
        while not stop_flag.is_set():
            # Drain control messages from parent process
            while not cmd_q.empty():
                msg = cmd_q.get_nowait()
                c = msg.get("cmd")
                if c == "stop":
                    stop_flag.set()
                    break
                if c == "trigger":
                    enter_awake("manual")
                elif c == "followup":
                    wait_s = float(msg.get("sec", 6.0))
                    enter_awake("followup", quiet=True, wait_sec=wait_s)
                elif c == "pause":
                    mode = "paused"
                    barge_streak = 0
                    emit({"event": "state", "state": "speaking", "detail": "Respondiendo..."})
                elif c == "resume":
                    if mode == "paused":
                        mode = "idle"
                        barge_streak = 0
                        wake_rec.Reset()
                        ignore_until_ts = time.monotonic() + 0.4
                        emit({"event": "state", "state": "listening", "detail": f"Esperando «Hola {assistant_name}»"})
                elif c == "evict_whisper":
                    _whisper_cache.clear()
                elif c == "config":
                    if "vadThreshold" in msg:
                        vad_threshold = max(80, int(msg["vadThreshold"]))
                    if "silenceTimeoutSec" in msg:
                        silence_timeout = max(0.7, float(msg["silenceTimeoutSec"]))
                    if "commandMaxSec" in msg:
                        command_max_sec = max(4.0, float(msg["commandMaxSec"]))
                    if "whisperKeepAliveSec" in msg:
                        _whisper_cache.set_ttl(float(msg["whisperKeepAliveSec"]))
                    if "bargeInEnabled" in msg:
                        barge_in_enabled = bool(msg["bargeInEnabled"])
                    if "assistantName" in msg:
                        assistant_name = str(msg["assistantName"])
                    if "wakePhrases" in msg:
                        wake_phrases = list(msg["wakePhrases"])
                    if "greetingWords" in msg:
                        greeting_words = list(msg["greetingWords"])
                    grammar_list = build_wake_grammar(assistant_name, wake_phrases, greeting_words)
                    wake_rec = KaldiRecognizer(model, SAMPLE_RATE, json.dumps(grammar_list, ensure_ascii=False))

            while not result_q.empty():
                final_cmd = result_q.get_nowait()
                if mode == "transcribing":
                    _emit_final_command(final_cmd)

            if stop_flag.is_set():
                break

            chunk = stdout.read(CHUNK_BYTES)
            if not chunk:
                if rec_proc.poll() is not None:
                    safe_emit({"event": "error", "message": "La captura de audio se cerró inesperadamente"})
                    break
                continue

            now = time.monotonic()
            rms = calc_rms(chunk)
            if now - last_level_ts >= 0.15:
                last_level_ts = now
                safe_emit({"event": "level", "rms": rms})

            if now - last_evict_ts >= 15.0:
                last_evict_ts = now
                if _whisper_cache.evict_if_idle():
                    safe_emit({"event": "whisper_evicted"})

            if mode == "paused":
                if barge_in_enabled and rms >= max(vad_threshold * 3, 950):
                    barge_streak += 1
                    if barge_streak >= 3:
                        barge_streak = 0
                        safe_emit({"event": "barge_in"})
                        enter_awake("barge_in", quiet=True, wait_sec=5.5)
                        awake_pre.append(chunk)
                else:
                    barge_streak = 0
                continue

            if mode == "transcribing" or now < ignore_until_ts:
                continue

            if mode == "idle":
                if rms >= vad_threshold:
                    if now > wake_active_until:
                        # Feed pre-roll so the beginning of "hola" is captured cleanly.
                        for prev in pre_roll:
                            wake_rec.AcceptWaveform(prev)
                    wake_active_until = now + 0.85
                else:
                    pre_roll.append(chunk)

                if now <= wake_active_until:
                    done = wake_rec.AcceptWaveform(chunk)
                    text = ""
                    if done:
                        text = json.loads(wake_rec.Result()).get("text", "")
                    else:
                        text = json.loads(wake_rec.PartialResult()).get("partial", "")

                    if text and match_wake_grammar(text, wake_phrases, assistant_name):
                        enter_awake(text)
                elif wake_active_until > 0:
                    # Flush trailing buffer once speech segment ended
                    final_txt = json.loads(wake_rec.FinalResult()).get("text", "").strip()
                    wake_active_until = 0.0
                    pre_roll.clear()
                    if final_txt and match_wake_grammar(final_txt, wake_phrases, assistant_name):
                        enter_awake(final_txt)
                    else:
                        if final_txt:
                            emit({"event": "wake_miss", "text": final_txt})
                        wake_rec.Reset()

            elif mode == "awake":
                if rms >= vad_threshold:
                    if not in_speech:
                        awake_pcm.extend(awake_pre)
                        awake_pre.clear()
                    in_speech = True
                    last_speech_ts = now
                if in_speech:
                    awake_pcm.append(chunk)
                else:
                    awake_pre.append(chunk)

                done = cmd_rec.AcceptWaveform(chunk)
                if done:
                    res = json.loads(cmd_rec.Result()).get("text", "").strip()
                    if res:
                        last_partial = res
                        emit({"event": "partial", "text": res})
                        if now - last_speech_ts >= silence_timeout * 0.85:
                            finish_awake(res)
                else:
                    part = json.loads(cmd_rec.PartialResult()).get("partial", "").strip()
                    if part and part != last_partial:
                        last_partial = part
                        emit({"event": "partial", "text": part})

                if mode == "awake":
                    elapsed = now - awake_start_ts
                    silence_dur = now - last_speech_ts
                    if elapsed >= command_max_sec or (in_speech and silence_dur >= silence_timeout) or (not in_speech and elapsed >= followup_wait_sec):
                        final_txt = json.loads(cmd_rec.FinalResult()).get("text", "").strip()
                        finish_awake(final_txt or last_partial)

    finally:
        _whisper_cache.clear()
        try:
            rec_proc.terminate()
            rec_proc.wait(timeout=1.5)
        except Exception:
            try:
                rec_proc.kill()
            except Exception:
                pass
        emit({"event": "state", "state": "off", "detail": "Escucha detenida"})

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
