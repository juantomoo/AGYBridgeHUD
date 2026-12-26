"""Standalone voice assistant controller ('Hola Xisqua') for AGY Bridge HUD."""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import threading
import time
import urllib.parse
import urllib.request
from pathlib import Path

from PyQt6.QtCore import QObject, QProcess, QTimer, pyqtProperty, pyqtSignal, pyqtSlot

from backend.voice_router import _PROTECTED_CLOSE_BINS, route_command
from backend.voice_sounds import (
    DEFAULT_TTS_VOICE,
    PIPER_VOICES,
    clear_tts_cache,
    delete_unused_whisper_models,
    ensure_sounds,
    get_storage_stats,
    is_piper_model_ready,
    play_sound,
    speak_text,
    stop_speaking,
)


class VoiceAssistant(QObject):
    """Owns config/voice.json, low-CPU wake worker subprocess, chimes, and command routing."""

    stateChanged = pyqtSignal()
    configChanged = pyqtSignal()
    activityChanged = pyqtSignal()
    storageChanged = pyqtSignal()
    hudRequested = pyqtSignal(str, int)  # ('show'|'hide'|'tab', tab_idx)
    kdeActionRequested = pyqtSignal(str)
    _resumeRequested = pyqtSignal(bool)
    _respondRequested = pyqtSignal(str, str, bool)
    _noticeRequested = pyqtSignal(str, str)
    notice = pyqtSignal(str, str)

    def __init__(
        self,
        config_path: Path,
        agy_bridge,
        media_ctrl,
        device_ctrl,
        app_launcher,
        sys_mon,
        debug_bus=None,
        parent: QObject | None = None,
    ) -> None:
        super().__init__(parent)
        self._config_path = config_path
        self._agy = agy_bridge
        self._media = media_ctrl
        self._device = device_ctrl
        self._launcher = app_launcher
        self._sys_mon = sys_mon
        self._debug = debug_bus

        self._config: dict = self._load_config()
        self._state: str = "off"  # off | loading | listening | awake | processing | speaking | error
        self._status_detail: str = f"En espera · Di «Hola {self.assistantName}» al activar"
        self._last_heard: str = ""
        self._last_reply: str = ""
        self._live_partial: str = ""
        self._audio_level: int = 0
        self._buf: str = ""
        self._awaiting_agy_reply: bool = False
        self._open_followup_after_speech: bool = False
        self._storage_stats: dict = get_storage_stats(str(self._config.get("whisperModel", "small")))

        self._agy.replyReady.connect(self._on_agy_reply)
        self._agy.runner.turnFinished.connect(self._on_agy_turn_finished)

        self._worker = QProcess(self)
        self._worker.readyReadStandardOutput.connect(self._on_stdout)
        self._worker.readyReadStandardError.connect(self._on_stderr)
        self._worker.finished.connect(self._on_finished)
        self._resumeRequested.connect(self._schedule_resume)
        self._respondRequested.connect(self._on_async_respond)
        self._noticeRequested.connect(self._emit_notice)

        ensure_sounds()
        if self._config.get("enabled", False):
            QTimer.singleShot(1400, self.startListening)

    def _dlog(self, level: str, msg: str) -> None:
        if self._debug is not None:
            self._debug.log(level, "VOICE", msg)

    # ---------- Config ----------
    def _load_config(self) -> dict:
        defaults = {
            "enabled": False,
            "assistantName": "Xisqua",
            "pronunciation": "Shiscua",
            "wakePhrases": [
                "hola is cua", "hola chi cua", "hola si cua", "hola chis cua",
                "hola es cua", "hola chispa", "hola cisco", "oye chis cua",
            ],
            "greetingWords": ["hola", "ola", "oye", "ey", "hey", "ok"],
            "chimeEnabled": True,
            "speakReplies": True,
            "speakVoice": DEFAULT_TTS_VOICE,
            "speakRate": 158,
            "speakPitch": 56,
            "vadThreshold": 260,
            "silenceTimeoutSec": 1.3,
            "commandMaxSec": 12.0,
            "modelPath": "~/.local/share/agy-bridge-hud/models/vosk-model-small-es-0.42",
            "defaultCity": "",
            "whisperModel": "small",
            "whisperKeepAliveSec": 180,
            "followUpSec": 6,
            "bargeInEnabled": False,
            "personaPrompt": "Responde en español como {name} (pronunciado {pron}), el asistente de voz de AGY Bridge HUD en Linux. Sé muy breve, claro y práctico (1 a 3 frases cortas, sin bloques de código ni rodeos).",
        }
        try:
            loaded = json.loads(self._config_path.read_text(encoding="utf-8"))
            defaults.update(loaded)
        except Exception:
            pass
        return defaults

    def _save_config(self) -> None:
        try:
            self._config_path.parent.mkdir(parents=True, exist_ok=True)
            self._config_path.write_text(json.dumps(self._config, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        except OSError as exc:
            self._dlog("WARN", f"No se pudo guardar voice.json: {exc}")

    # ---------- Properties ----------
    @pyqtProperty(bool, notify=stateChanged)
    def running(self) -> bool:
        return self._worker.state() != QProcess.ProcessState.NotRunning

    @pyqtProperty(bool, notify=configChanged)
    def enabled(self) -> bool:
        return bool(self._config.get("enabled", False))

    @pyqtProperty(str, notify=stateChanged)
    def state(self) -> str:
        return self._state

    @pyqtProperty(str, notify=stateChanged)
    def statusDetail(self) -> str:
        return self._status_detail

    @pyqtProperty(str, notify=configChanged)
    def assistantName(self) -> str:
        return str(self._config.get("assistantName", "Xisqua"))

    @pyqtProperty(str, notify=configChanged)
    def pronunciation(self) -> str:
        return str(self._config.get("pronunciation", "Shiscua"))

    @pyqtProperty(str, notify=configChanged)
    def wakePhrasesText(self) -> str:
        return ", ".join(self._config.get("wakePhrases", []))

    @pyqtProperty(bool, notify=configChanged)
    def chimeEnabled(self) -> bool:
        return bool(self._config.get("chimeEnabled", True))

    @pyqtProperty(bool, notify=configChanged)
    def speakReplies(self) -> bool:
        return bool(self._config.get("speakReplies", True))

    @pyqtProperty(int, notify=configChanged)
    def vadThreshold(self) -> int:
        return int(self._config.get("vadThreshold", 480))

    @pyqtProperty(int, notify=configChanged)
    def speakRate(self) -> int:
        return int(self._config.get("speakRate", 158))

    @pyqtProperty(str, notify=configChanged)
    def speakVoice(self) -> str:
        val = str(self._config.get("speakVoice", DEFAULT_TTS_VOICE))
        return val if val in PIPER_VOICES else DEFAULT_TTS_VOICE

    @pyqtProperty(int, notify=configChanged)
    def speakPitch(self) -> int:
        return int(self._config.get("speakPitch", 56))

    @pyqtProperty("QVariantList", constant=True)
    def availableVoices(self) -> list[dict]:
        return [
            {"id": vid, "label": meta["label"]}
            for vid, meta in PIPER_VOICES.items()
        ]

    @pyqtProperty(bool, notify=configChanged)
    def modelReady(self) -> bool:
        mp = os.path.expanduser(str(self._config.get("modelPath", "")))
        return os.path.isdir(mp)

    @pyqtProperty(str, notify=activityChanged)
    def lastHeard(self) -> str:
        return self._last_heard

    @pyqtProperty(str, notify=activityChanged)
    def lastReply(self) -> str:
        return self._last_reply

    @pyqtProperty(str, notify=activityChanged)
    def livePartial(self) -> str:
        return self._live_partial

    @pyqtProperty(int, notify=activityChanged)
    def audioLevel(self) -> int:
        return self._audio_level

    @pyqtProperty(str, notify=configChanged)
    def defaultCity(self) -> str:
        return str(self._config.get("defaultCity", ""))

    @pyqtProperty(int, notify=configChanged)
    def whisperKeepAliveSec(self) -> int:
        return int(self._config.get("whisperKeepAliveSec", 180))

    @pyqtProperty(int, notify=configChanged)
    def followUpSec(self) -> int:
        return int(self._config.get("followUpSec", 6))

    @pyqtProperty(bool, notify=configChanged)
    def bargeInEnabled(self) -> bool:
        return bool(self._config.get("bargeInEnabled", False))

    @pyqtProperty("QVariantMap", notify=storageChanged)
    def storageStats(self) -> dict:
        return self._storage_stats

    # ---------- Controls ----------
    @pyqtSlot(bool)
    def setEnabled(self, enabled: bool) -> None:
        val = bool(enabled)
        self._config["enabled"] = val
        self._save_config()
        self.configChanged.emit()
        if val:
            self.startListening()
        else:
            self.stopListening()

    @pyqtSlot()
    def toggleListening(self) -> None:
        self.setEnabled(not self.running)

    @pyqtSlot()
    def startListening(self) -> None:
        if self.running:
            return
        if not self.modelReady:
            self._state = "error"
            self._status_detail = "Falta el modelo Vosk (~39 MB)"
            self.stateChanged.emit()
            self.notice.emit("error", self._status_detail)
            return
        if self._media.micMuted:
            self.notice.emit("warn", "Tu micrófono está silenciado — actívalo para decir «Hola " + self.assistantName + "»")

        worker_script = str(Path(__file__).resolve().parent / "voice_worker.py")
        self._buf = ""
        self._state = "loading"
        self._status_detail = "Iniciando escucha ligera..."
        self.stateChanged.emit()
        self._dlog("INFO", f"Iniciando worker de voz ({self.assistantName})")
        self._worker.start(sys.executable, [worker_script, json.dumps(self._config, ensure_ascii=False)])

    @pyqtSlot()
    def stopListening(self) -> None:
        if self.running:
            self._send_worker({"cmd": "stop"})
            QTimer.singleShot(900, self._force_stop_worker)
        self._state = "off"
        self._audio_level = 0
        self._live_partial = ""
        self._status_detail = "Escucha desactivada (0% CPU)"
        self.stateChanged.emit()
        self.activityChanged.emit()

    def _force_stop_worker(self) -> None:
        if self.running:
            self._worker.kill()

    def shutdown(self) -> None:
        if self.running:
            self._send_worker({"cmd": "stop"})
            if not self._worker.waitForFinished(700):
                self._worker.kill()
                self._worker.waitForFinished(300)

    @pyqtSlot()
    def triggerNow(self) -> None:
        """Manually enters command-listening mode without saying the wake phrase (also acts as barge-in)."""
        stop_speaking()
        self._open_followup_after_speech = False
        if not self.running:
            self._config["enabled"] = True
            self._save_config()
            self.configChanged.emit()
            self.startListening()
            QTimer.singleShot(1800, lambda: self._send_worker({"cmd": "trigger"}))
            return
        self._send_worker({"cmd": "trigger"})

    @pyqtSlot()
    def stopSpeaking(self) -> None:
        """Stops active TTS playback immediately."""
        stopped = stop_speaking()
        self._open_followup_after_speech = False
        if stopped:
            self._dlog("INFO", "Reproducción TTS interrumpida")
        if self.running:
            self._send_worker({"cmd": "resume"})

    @pyqtSlot(str)
    def setDefaultCity(self, city: str) -> None:
        self._config["defaultCity"] = (city or "").strip()
        self._save_config()
        self.configChanged.emit()
        self._dlog("OK", f"Ciudad predeterminada de clima: {self._config['defaultCity'] or '(sin definir)'}")

    @pyqtSlot(int)
    def setWhisperKeepAliveSec(self, sec: int) -> None:
        val = max(0, min(900, int(sec)))
        self._config["whisperKeepAliveSec"] = val
        self._save_config()
        self.configChanged.emit()
        if self.running:
            self._send_worker({"cmd": "config", "whisperKeepAliveSec": val})

    @pyqtSlot(int)
    def setFollowUpSec(self, sec: int) -> None:
        val = max(0, min(15, int(sec)))
        self._config["followUpSec"] = val
        self._save_config()
        self.configChanged.emit()

    @pyqtSlot(bool)
    def setBargeInEnabled(self, enabled: bool) -> None:
        val = bool(enabled)
        self._config["bargeInEnabled"] = val
        self._save_config()
        self.configChanged.emit()
        if self.running:
            self._send_worker({"cmd": "config", "bargeInEnabled": val})

    @pyqtSlot()
    def refreshStorageStats(self) -> None:
        self._storage_stats = get_storage_stats(str(self._config.get("whisperModel", "small")))
        self.storageChanged.emit()

    @pyqtSlot()
    def clearTtsCacheAction(self) -> None:
        count, mb = clear_tts_cache()
        self.refreshStorageStats()
        msg = f"Caché TTS limpiada: {count} archivos ({mb:.1f} MB liberados)"
        self._dlog("OK", msg)
        self.notice.emit("ok", msg)

    @pyqtSlot()
    def clearUnusedWhisperModelsAction(self) -> None:
        active = str(self._config.get("whisperModel", "small"))
        count, mb = delete_unused_whisper_models(active)
        self.refreshStorageStats()
        if count > 0:
            msg = f"Modelos Whisper inactivos eliminados: {count} ({mb:.1f} MB liberados)"
            self._dlog("OK", msg)
            self.notice.emit("ok", msg)
        else:
            self.notice.emit("info", f"No hay modelos Whisper inactivos (activo: {active})")

    @pyqtSlot(str, str, str)
    def saveVoiceSettings(self, name: str, pronunciation: str, phrases_csv: str) -> None:
        clean_name = (name or "").strip() or "Xisqua"
        clean_pron = (pronunciation or "").strip() or clean_name
        phrases = [p.strip().lower() for p in (phrases_csv or "").split(",") if p.strip()]
        self._config["assistantName"] = clean_name
        self._config["pronunciation"] = clean_pron
        if phrases:
            self._config["wakePhrases"] = phrases
        self._save_config()
        self.configChanged.emit()
        if self.running:
            self._send_worker({
                "cmd": "config",
                "assistantName": clean_name,
                "wakePhrases": self._config["wakePhrases"],
            })
        self._dlog("OK", f"Asistente actualizado: {clean_name} ({clean_pron})")
        self.notice.emit("ok", f"Asistente guardado: «Hola {clean_name}»")

    @pyqtSlot(bool)
    def setChimeEnabled(self, enabled: bool) -> None:
        self._config["chimeEnabled"] = bool(enabled)
        self._save_config()
        self.configChanged.emit()

    @pyqtSlot(bool)
    def setSpeakReplies(self, enabled: bool) -> None:
        self._config["speakReplies"] = bool(enabled)
        self._save_config()
        self.configChanged.emit()

    @pyqtSlot(int)
    def setVadThreshold(self, threshold: int) -> None:
        val = max(100, min(2500, int(threshold)))
        self._config["vadThreshold"] = val
        self._save_config()
        self.configChanged.emit()
        if self.running:
            self._send_worker({"cmd": "config", "vadThreshold": val})

    @pyqtSlot(int)
    def setSpeakRate(self, rate: int) -> None:
        val = max(120, min(240, int(rate)))
        self._config["speakRate"] = val
        self._save_config()
        self.configChanged.emit()

    @pyqtSlot(str)
    def setSpeakVoice(self, voice_id: str) -> None:
        val = (voice_id or "").strip()
        if val:
            self._config["speakVoice"] = val
            self._save_config()
            self.configChanged.emit()
            self._dlog("OK", f"Voz cambiada a {val}")

    @pyqtSlot(int)
    def setSpeakPitch(self, pitch: int) -> None:
        val = max(25, min(90, int(pitch)))
        self._config["speakPitch"] = val
        self._save_config()
        self.configChanged.emit()

    @pyqtSlot()
    def testChime(self) -> None:
        play_sound("wake")

    @pyqtSlot()
    def testSpeech(self) -> None:
        text = f"Hola, soy {self.pronunciation}. Puente de mando listo."
        self._respond(text, speak=True)

    @pyqtSlot(str)
    def simulateCommand(self, text: str) -> None:
        clean = (text or "").strip()
        if not clean:
            return
        self._handle_command(clean)

    # ---------- Worker IPC ----------
    def _send_worker(self, payload: dict) -> None:
        if self.running:
            self._worker.write((json.dumps(payload, ensure_ascii=False) + "\n").encode("utf-8"))

    def _on_stdout(self) -> None:
        raw = bytes(self._worker.readAllStandardOutput()).decode("utf-8", errors="replace")
        self._buf += raw
        while "\n" in self._buf:
            line, self._buf = self._buf.split("\n", 1)
            self._handle_worker_event(line.strip())

    def _on_stderr(self) -> None:
        raw = bytes(self._worker.readAllStandardError()).decode("utf-8", errors="replace").strip()
        if raw and "Ignoring word missing" not in raw:
            self._dlog("WARN", f"worker: {raw[:200]}")

    def _on_finished(self, exit_code: int, _status) -> None:
        if self._state not in ("off", "error"):
            self._state = "off"
            self._status_detail = f"Worker finalizado (exit {exit_code})"
            self._audio_level = 0
            self.stateChanged.emit()
            self.activityChanged.emit()

    def _handle_worker_event(self, line: str) -> None:
        if not line:
            return
        try:
            evt = json.loads(line)
        except json.JSONDecodeError:
            return
        kind = evt.get("event")
        if kind == "level":
            lvl = int(evt.get("rms", 0))
            if abs(lvl - self._audio_level) >= 40 or (lvl == 0 and self._audio_level != 0):
                self._audio_level = lvl
                self.activityChanged.emit()
        elif kind == "state":
            st = str(evt.get("state", "off"))
            self._state = st
            self._status_detail = str(evt.get("detail", st))
            self.stateChanged.emit()
        elif kind == "wake":
            matched = str(evt.get("matched", ""))
            stop_speaking()
            self._open_followup_after_speech = False
            self._live_partial = ""
            self._dlog("OK", f"Wake detectado: «{matched}»")
            if self.chimeEnabled:
                play_sound("wake")
            self.notice.emit("ok", f"{self.assistantName} activa — te escucho")
            self.activityChanged.emit()
        elif kind == "barge_in":
            stop_speaking()
            self._open_followup_after_speech = False
            self._dlog("INFO", "Barge-in detectado: lectura interrumpida")
        elif kind == "whisper_evicted":
            self._dlog("INFO", "Whisper descargado de RAM por inactividad (TTL)")
        elif kind == "wake_miss":
            heard = str(evt.get("text", "")).strip()
            if heard:
                self._live_partial = f"({heard})"
                self._dlog("INFO", f"Escuché (sin wake): «{heard}»")
                self.activityChanged.emit()
        elif kind == "partial":
            self._live_partial = str(evt.get("text", ""))
            self.activityChanged.emit()
        elif kind == "command":
            text = str(evt.get("text", "")).strip()
            self._live_partial = ""
            if text:
                self._handle_command(text)
            else:
                if self.chimeEnabled:
                    play_sound("cancel")
                self._dlog("INFO", "Sin comando tras activación")
            self.activityChanged.emit()
        elif kind == "error":
            msg = str(evt.get("message", "Error de voz"))
            self._state = "error"
            self._status_detail = msg
            self._dlog("ERROR", msg)
            if self.chimeEnabled:
                play_sound("error")
            self.notice.emit("error", msg)
            self.stateChanged.emit()

    # ---------- Command execution ----------
    @staticmethod
    def _clean_for_speech(text: str) -> str:
        t = re.sub(r"```[\s\S]*?```", " ", text or "")
        t = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", t)
        t = re.sub(r"https?://\S+", "", t)
        t = re.sub(r"[`*_#>~]", "", t)
        t = re.sub(r"^\s*[-•]\s+", "", t, flags=re.MULTILINE)
        t = re.sub(r"\s+", " ", t).strip()
        if len(t) > 420:
            cut = t[:420].rfind(".")
            t = t[: cut + 1] if cut >= 120 else t[:420]
        return t

    @pyqtSlot(str)
    def _on_agy_reply(self, reply: str) -> None:
        if not self._awaiting_agy_reply:
            return
        self._awaiting_agy_reply = False
        spoken = self._clean_for_speech(reply)
        if spoken:
            self._dlog("OK", f"Leyendo respuesta AGY ({len(spoken)} chars)")
            wants_followup = self.followUpSec > 0
            self._respond(spoken, speak=True, chime="done", follow_up=wants_followup)

    @pyqtSlot(int, bool)
    def _on_agy_turn_finished(self, exit_code: int, _quota: bool) -> None:
        if self._awaiting_agy_reply and exit_code != 0:
            self._awaiting_agy_reply = False

    def _close_safe_bin(self, bin_name: str, exact_only: bool = True) -> None:
        allowed = {"strawberry", "vlc", "kcalc", "kwrite", "okular", "gwenview", "systemsettings", "plasma-systemmonitor", "spectacle", "firefox"}
        if bin_name.lower() in _PROTECTED_CLOSE_BINS:
            return
        if exact_only and bin_name not in allowed:
            return
        try:
            if bin_name in ("strawberry", "vlc") and shutil.which("qdbus-qt6"):
                res = subprocess.run(
                    ["qdbus-qt6", f"org.mpris.MediaPlayer2.{bin_name}", "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Quit"],
                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3.0, check=False,
                )
                if res.returncode == 0:
                    return
            subprocess.run(["pkill", "-x", bin_name], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3.0, check=False)
        except Exception as exc:
            self._dlog("WARN", f"No se pudo cerrar {bin_name}: {exc}")

    def _fetch_weather_async(self, city: str, include_time: bool, include_date: bool) -> None:
        prefix_parts: list[str] = []
        if include_time:
            prefix_parts.append(f"Son las {time.strftime('%H:%M')}.")
        if include_date:
            prefix_parts.append(f"Hoy es {time.strftime('%d/%m/%Y')}.")

        if not city:
            msg = " ".join([*prefix_parts, "Configura tu ciudad predeterminada en Voz 05-B o dime: clima en tu ciudad."]).strip()
            self._respond(msg, chime="done", follow_up=self.followUpSec > 0)
            return

        def worker() -> None:
            encoded = urllib.parse.quote(city)
            url = f"https://wttr.in/{encoded}?format=%C+%t+viento+%w&lang=es"
            try:
                req = urllib.request.Request(url, headers={"User-Agent": "curl/8.0"})
                with urllib.request.urlopen(req, timeout=5.0) as resp:
                    raw = resp.read().decode("utf-8", errors="replace").strip()
                clean = re.sub(r"\s+", " ", raw).replace("+", "")
                body = f"En {city}: {clean}." if clean and "Unknown" not in clean else f"No encontré datos del clima para {city}."
            except Exception as exc:
                self._dlog("WARN", f"Clima local falló ({city}): {exc}")
                body = f"No pude consultar el clima de {city} en este momento."
            final_msg = " ".join([*prefix_parts, body]).strip()
            try:
                self._respondRequested.emit(final_msg, "done", False)
            except RuntimeError:
                pass

        threading.Thread(target=worker, daemon=True).start()

    @pyqtSlot(str, str, bool)
    def _on_async_respond(self, text: str, chime: str, follow_up: bool) -> None:
        self._dlog("OK", f"Respuesta local async: {text}")
        self._respond(text, chime=chime, follow_up=follow_up)
        self.notice.emit("ok", f"{self.assistantName}: {text}")

    @pyqtSlot(str, str)
    def _emit_notice(self, level: str, msg: str) -> None:
        self._dlog("INFO" if level != "error" else "ERROR", msg)
        self.notice.emit(level, msg)

    def _on_speech_status(self, level: str, msg: str) -> None:
        try:
            self._noticeRequested.emit(level, msg)
        except RuntimeError:
            pass

    @pyqtSlot(bool)
    def _schedule_resume(self, follow_up: bool) -> None:
        if follow_up and self.followUpSec > 0 and self.running:
            sec = self.followUpSec
            QTimer.singleShot(280, lambda: self._send_worker({"cmd": "followup", "sec": sec}))
        else:
            QTimer.singleShot(250, lambda: self._send_worker({"cmd": "resume"}))

    def _on_speech_done(self) -> None:
        fu = self._open_followup_after_speech
        self._open_followup_after_speech = False
        try:
            self._resumeRequested.emit(fu)
        except RuntimeError:
            pass

    def _respond(self, text: str, speak: bool | None = None, chime: str = "", follow_up: bool = False) -> None:
        self._last_reply = text
        self.activityChanged.emit()
        if chime and self.chimeEnabled:
            play_sound(chime)
        should_speak = self.speakReplies if speak is None else speak
        if should_speak and text:
            self._open_followup_after_speech = bool(follow_up and self.followUpSec > 0)
            if self.running:
                self._send_worker({"cmd": "pause"})
            voice_id = self.speakVoice
            if voice_id in PIPER_VOICES and not is_piper_model_ready(voice_id):
                self._emit_notice("info", f"Descargando voz {PIPER_VOICES[voice_id]['label']}...")
            speak_text(
                text,
                voice=voice_id,
                rate=int(self._config.get("speakRate", 158)),
                pitch=int(self._config.get("speakPitch", 56)),
                on_done=self._on_speech_done,
                on_status=self._on_speech_status,
            )

    def _handle_command(self, text: str) -> None:
        self._last_heard = text
        self.activityChanged.emit()
        self._dlog("INFO", f"Orden: «{text}»")
        decision = route_command(
            text,
            apps=self._launcher.apps,
            system_apps=self._launcher.systemApps,
            default_city=self.defaultCity,
        )
        kind = decision.get("kind")

        if kind == "cancel":
            stop_speaking()
            self._open_followup_after_speech = False
            reply = str(decision.get("reply", ""))
            if reply:
                self._respond(reply, chime="cancel")
            else:
                self._last_reply = "Silencio."
                self.activityChanged.emit()
            return

        if kind == "local":
            action = decision.get("action")
            val = decision.get("value")
            reply = str(decision.get("reply", "Hecho."))
            if action == "agy_kill":
                self._agy.killActiveTask()
            elif action == "media_pause":
                _ok, msg = self._media.pauseMusic()
                reply = msg
            elif action == "media_play":
                _ok, msg = self._media.playMusic()
                reply = msg
            elif action == "media_next":
                self._media.nextTrack()
            elif action == "media_prev":
                self._media.prevTrack()
            elif action == "mute":
                if bool(val) != self._media.muted:
                    self._media.toggleMute()
            elif action == "mic_mute":
                if bool(val) != self._media.micMuted:
                    self._media.toggleMicMute()
            elif action == "vol_set":
                self._media.setVolume(int(val))
            elif action == "vol_delta":
                self._media.adjustVolume(int(val))
            elif action == "brightness_set":
                self._device.setBrightness(int(val))
            elif action == "brightness_delta":
                self._device.setBrightness(self._device.brightnessPercent + int(val))
            elif action == "wifi":
                self._device.setWifi(bool(val))
            elif action == "bt":
                self._device.setBluetooth(bool(val))
            elif action == "power":
                self._device.setPowerProfile(str(val))
            elif action == "mission":
                self._device.activateMission(str(val))
            elif action == "sys_action":
                self._launcher.systemAction(str(val))
            elif action == "kde_capture_analyze":
                self.kdeActionRequested.emit("capture_analyze")
            elif action == "kde_desktop_next":
                self.kdeActionRequested.emit("desktop_next")
            elif action == "kde_desktop_prev":
                self.kdeActionRequested.emit("desktop_prev")
            elif action == "kde_show_desktop":
                self.kdeActionRequested.emit("show_desktop")
            elif action == "launch_app":
                self._launcher.launchApp(str(val))
            elif action == "launch_desktop":
                self._launcher.launchDesktopApp(str(val))
            elif action == "launch_bin":
                self._launcher.launchBinaryOrApp(str(val))
            elif action == "close_bin":
                self._close_safe_bin(str(val), exact_only=True)
            elif action == "close_desktop":
                self._close_safe_bin(str(val), exact_only=False)
            elif action == "hud_show":
                self.hudRequested.emit("show", int(val or 0))
            elif action == "hud_hide":
                self.hudRequested.emit("hide", 0)
            elif action == "hud_tab":
                self.hudRequested.emit("tab", int(val or 0))
            elif action == "speak_weather":
                self._fetch_weather_async(
                    str(val or ""),
                    bool(decision.get("includeTime", False)),
                    bool(decision.get("includeDate", False)),
                )
                return
            elif action == "speak_status":
                if val == "battery":
                    bp = self._sys_mon.batteryPercent
                    reply = f"Batería al {int(bp)} por ciento{' conectada a corriente' if self._sys_mon.batteryPlugged else ''}." if bp >= 0 else "Equipo conectado a corriente."
                elif val == "disk":
                    free_gb = max(0.0, self._sys_mon.diskTotalGb - self._sys_mon.diskUsedGb)
                    reply = f"Tienes {free_gb:.0f} gigas libres de {self._sys_mon.diskTotalGb:.0f} ({int(self._sys_mon.diskPercent)} por ciento usado)."
                elif val == "system":
                    reply = (
                        f"CPU al {int(self._sys_mon.cpuPercent)} por ciento, "
                        f"memoria al {int(self._sys_mon.ramPercent)} por ciento y "
                        f"disco al {int(self._sys_mon.diskPercent)} por ciento."
                    )
                elif val == "date":
                    reply = f"Hoy es {time.strftime('%d/%m/%Y')}."
                elif val == "time":
                    reply = f"Son las {time.strftime('%H:%M')}."
                elif val == "identity":
                    reply = f"Soy {self.pronunciation}, tu asistente de voz en AGY Bridge HUD."
            self._dlog("OK", f"Acción local: {action} -> {reply}")
            self._respond(reply, chime="done")
            self.notice.emit("ok", f"{self.assistantName}: {reply}")
            return

        # Complex / research command -> dispatch directly to AGY and read the final answer aloud!
        persona = str(self._config.get("personaPrompt", "")).format(name=self.assistantName, pron=self.pronunciation)
        full_prompt = f"[{self.assistantName} voz] {persona}\n\nOrden por voz: {text}"
        self._awaiting_agy_reply = True
        self._respond("En ello.", chime="done")
        self.hudRequested.emit("tab", 1)
        self._agy.sendPrompt(full_prompt)

    def status_dict(self) -> dict:
        return {
            "enabled": self.enabled,
            "running": self.running,
            "state": self._state,
            "detail": self._status_detail,
            "assistantName": self.assistantName,
            "pronunciation": self.pronunciation,
            "modelReady": self.modelReady,
            "chimeEnabled": self.chimeEnabled,
            "speakReplies": self.speakReplies,
            "vadThreshold": self.vadThreshold,
            "lastHeard": self._last_heard,
            "lastReply": self._last_reply,
            "defaultCity": self.defaultCity,
            "whisperKeepAliveSec": self.whisperKeepAliveSec,
            "followUpSec": self.followUpSec,
            "bargeInEnabled": self.bargeInEnabled,
            "storage": self._storage_stats,
        }
