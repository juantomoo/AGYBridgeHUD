"""MPRIS D-Bus media player and non-blocking PipeWire (wpctl) audio controller."""

from __future__ import annotations

import re
import shutil
import subprocess
import threading
import time

from PyQt6.QtCore import QObject, QTimer, pyqtProperty, pyqtSignal, pyqtSlot

try:
    import dbus
except ImportError:  # pragma: no cover
    dbus = None


_VOL_RE = re.compile(r"Volume:\s*([0-9.]+)(\s*\[MUTED\])?")
_DEDICATED_PLAYERS = (
    "strawberry", "vlc", "elisa", "rhythmbox", "spotify",
    "amberol", "audacious", "clementine", "deadbeef", "mpv",
    "cmus", "haruna", "lollypop",
)
_BROWSER_PLAYERS = ("chromium", "chrome", "firefox", "brave", "vivaldi", "edge")


class MediaController(QObject):
    """Controls active MPRIS players via D-Bus and audio volume via async wpctl."""

    mediaChanged = pyqtSignal()
    audioChanged = pyqtSignal()
    _audioRead = pyqtSignal(int, bool, int, bool)
    notice = pyqtSignal(str, str)

    def __init__(self, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._bus = None
        if dbus is not None:
            try:
                self._bus = dbus.SessionBus()
            except Exception:
                self._bus = None

        self._players: list[dict] = []
        self._active_bus_name: str = ""
        self._active_label: str = "Sin reproductor"
        self._title: str = "Sin reproducción activa"
        self._artist: str = "MPRIS en espera"
        self._status: str = "Stopped"
        self._volume_percent: int = 0
        self._muted: bool = False
        self._mic_percent: int = 0
        self._mic_muted: bool = False
        self._audio_polling: bool = False
        self._pending_vol: int | None = None
        self._pending_mic: int | None = None

        self._audioRead.connect(self._apply_audio_state)

        self._vol_debounce = QTimer(self)
        self._vol_debounce.setSingleShot(True)
        self._vol_debounce.setInterval(120)
        self._vol_debounce.timeout.connect(self._flush_volume)

        self._mic_debounce = QTimer(self)
        self._mic_debounce.setSingleShot(True)
        self._mic_debounce.setInterval(120)
        self._mic_debounce.timeout.connect(self._flush_mic)

        self._timer = QTimer(self)
        self._timer.setInterval(2000)
        self._timer.timeout.connect(self.refresh)
        self._timer.start()

        self.refresh()

    @pyqtSlot(bool)
    def setVisible(self, visible: bool) -> None:
        self._timer.setInterval(2000 if visible else 6000)

    @pyqtProperty("QVariantList", notify=mediaChanged)
    def players(self) -> list[dict]:
        return self._players

    @pyqtProperty(str, notify=mediaChanged)
    def activePlayer(self) -> str:
        return self._active_label

    @pyqtProperty(str, notify=mediaChanged)
    def activeBusName(self) -> str:
        return self._active_bus_name

    @pyqtProperty(bool, notify=mediaChanged)
    def hasPlayer(self) -> bool:
        return bool(self._active_bus_name)

    @pyqtProperty(str, notify=mediaChanged)
    def title(self) -> str:
        return self._title

    @pyqtProperty(str, notify=mediaChanged)
    def artist(self) -> str:
        return self._artist

    @pyqtProperty(str, notify=mediaChanged)
    def status(self) -> str:
        return self._status

    @pyqtProperty(int, notify=audioChanged)
    def volumePercent(self) -> int:
        return self._volume_percent

    @pyqtProperty(bool, notify=audioChanged)
    def muted(self) -> bool:
        return self._muted

    @pyqtProperty(int, notify=audioChanged)
    def micPercent(self) -> int:
        return self._mic_percent

    @pyqtProperty(bool, notify=audioChanged)
    def micMuted(self) -> bool:
        return self._mic_muted

    @staticmethod
    def _is_dedicated_player(bus_name: str) -> bool:
        low = bus_name.lower()
        return any(p in low for p in _DEDICATED_PLAYERS)

    @staticmethod
    def _is_browser_player(bus_name: str) -> bool:
        low = bus_name.lower()
        return any(b in low for b in _BROWSER_PLAYERS)

    @classmethod
    def _player_rank(cls, player: dict) -> tuple[int, int]:
        """Higher rank wins when auto-selecting an MPRIS player."""
        status = player.get("status", "Stopped")
        bus_name = str(player.get("busName", ""))
        dedicated = 2 if cls._is_dedicated_player(bus_name) else (0 if cls._is_browser_player(bus_name) else 1)
        if status == "Playing":
            return (30 + dedicated, 1)
        if status == "Paused":
            return (20 + dedicated, 1)
        return (10 + dedicated, 1)

    @staticmethod
    def _pretty_player_name(bus_name: str) -> str:
        raw = bus_name.replace("org.mpris.MediaPlayer2.", "")
        base = raw.split(".")[0]
        return base.capitalize() if base else raw

    @pyqtSlot()
    def refresh(self) -> None:
        self._refresh_audio_async()
        self._refresh_mpris()

    def _refresh_audio_async(self) -> None:
        if self._audio_polling:
            return
        self._audio_polling = True

        def worker() -> None:
            try:
                vol, muted = self._read_wpctl("@DEFAULT_AUDIO_SINK@")
                mic_vol, mic_muted = self._read_wpctl("@DEFAULT_AUDIO_SOURCE@")
                try:
                    self._audioRead.emit(vol, muted, mic_vol, mic_muted)
                except RuntimeError:
                    pass
            finally:
                self._audio_polling = False

        threading.Thread(target=worker, daemon=True).start()

    @pyqtSlot(int, bool, int, bool)
    def _apply_audio_state(self, vol: int, muted: bool, mic_vol: int, mic_muted: bool) -> None:
        changed = (
            vol != self._volume_percent
            or muted != self._muted
            or mic_vol != self._mic_percent
            or mic_muted != self._mic_muted
        )
        self._volume_percent = vol
        self._muted = muted
        self._mic_percent = mic_vol
        self._mic_muted = mic_muted
        if changed:
            self.audioChanged.emit()

    @staticmethod
    def _read_wpctl(target: str) -> tuple[int, bool]:
        try:
            res = subprocess.run(
                ["wpctl", "get-volume", target],
                capture_output=True,
                text=True,
                timeout=1.5,
                check=False,
            )
            match = _VOL_RE.search(res.stdout or "")
            if not match:
                return 0, False
            level = int(round(float(match.group(1)) * 100))
            muted = bool(match.group(2))
            return max(0, min(150, level)), muted
        except Exception:
            return 0, False

    def _refresh_mpris(self) -> None:
        found: list[dict] = []
        if self._bus is None:
            self._clear_media()
            return

        try:
            names = [str(n) for n in self._bus.list_names() if str(n).startswith("org.mpris.MediaPlayer2.")]
        except Exception:
            self._clear_media()
            return

        for name in sorted(names):
            try:
                obj = self._bus.get_object(name, "/org/mpris/MediaPlayer2")
                props = dbus.Interface(obj, "org.freedesktop.DBus.Properties")
                status = str(props.Get("org.mpris.MediaPlayer2.Player", "PlaybackStatus"))
                meta = dict(props.Get("org.mpris.MediaPlayer2.Player", "Metadata"))
                title = str(meta.get("xesam:title") or "").strip()
                raw_artist = meta.get("xesam:artist")
                if isinstance(raw_artist, (list, tuple)):
                    artist = ", ".join(str(a) for a in raw_artist if str(a).strip())
                else:
                    artist = str(raw_artist or "").strip()
                found.append({
                    "busName": name,
                    "label": self._pretty_player_name(name),
                    "status": status,
                    "title": title or self._pretty_player_name(name),
                    "artist": artist or ("Reproduciendo" if status == "Playing" else status),
                })
            except Exception:
                continue

        if not found:
            self._clear_media()
            return

        selected = next((p for p in found if p["busName"] == self._active_bus_name), None)
        best = max(found, key=self._player_rank)
        if selected is None:
            selected = best
        elif self._player_rank(best) > self._player_rank(selected):
            # Prefer active/paused dedicated music players (e.g. Strawberry) over stopped browsers (Chromium).
            if best["status"] == "Playing" or (self._is_browser_player(selected["busName"]) and selected["status"] != "Playing"):
                selected = best

        changed = (
            found != self._players
            or selected["busName"] != self._active_bus_name
            or selected["label"] != self._active_label
            or selected["title"] != self._title
            or selected["artist"] != self._artist
            or selected["status"] != self._status
        )
        self._players = found
        self._active_bus_name = selected["busName"]
        self._active_label = selected["label"]
        self._title = selected["title"]
        self._artist = selected["artist"]
        self._status = selected["status"]
        if changed:
            self.mediaChanged.emit()

    def _clear_media(self) -> None:
        if not self._active_bus_name and not self._players and self._status == "Stopped":
            return
        self._players = []
        self._active_bus_name = ""
        self._active_label = "Sin reproductor"
        self._title = "Sin reproducción activa"
        self._artist = "MPRIS en espera"
        self._status = "Stopped"
        self.mediaChanged.emit()

    def _mpris_call(self, method: str) -> None:
        if not self._bus or not self._active_bus_name:
            self.notice.emit("warn", "No hay reproductor multimedia activo")
            return
        try:
            obj = self._bus.get_object(self._active_bus_name, "/org/mpris/MediaPlayer2")
            player = dbus.Interface(obj, "org.mpris.MediaPlayer2.Player")
            getattr(player, method)()
            QTimer.singleShot(250, self._refresh_mpris)
        except Exception as exc:
            self.notice.emit("error", f"Error MPRIS ({method}): {exc}")

    @pyqtSlot(str)
    def selectPlayer(self, bus_name: str) -> None:
        if any(p["busName"] == bus_name for p in self._players):
            self._active_bus_name = bus_name
            self._refresh_mpris()

    @pyqtSlot()
    def cyclePlayer(self) -> None:
        if len(self._players) < 2:
            return
        idx = next((i for i, p in enumerate(self._players) if p["busName"] == self._active_bus_name), -1)
        next_player = self._players[(idx + 1) % len(self._players)]
        self._active_bus_name = next_player["busName"]
        self._refresh_mpris()
        self.notice.emit("ok", f"Reproductor: {next_player['label']}")

    @pyqtSlot()
    def playPause(self) -> None:
        self._mpris_call("PlayPause")

    def _call_bus_method(self, bus_name: str, method: str) -> bool:
        if not self._bus or not bus_name:
            return False
        try:
            obj = self._bus.get_object(bus_name, "/org/mpris/MediaPlayer2")
            player = dbus.Interface(obj, "org.mpris.MediaPlayer2.Player")
            getattr(player, method)()
            return True
        except Exception:
            return False

    @staticmethod
    def _is_proc_running(name: str) -> bool:
        try:
            res = subprocess.run(["pgrep", "-x", name], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=1.0, check=False)
            return res.returncode == 0
        except Exception:
            return False

    def playMusic(self) -> tuple[bool, str]:
        """Reliably starts music playback, preferring dedicated players over idle browsers."""
        self._refresh_mpris()
        candidates = sorted(self._players, key=self._player_rank, reverse=True)
        for p in candidates:
            if p["status"] == "Playing":
                return True, f"Ya está sonando {p['label']}."

        # Prefer dedicated players (Strawberry, VLC, etc.) over idle Chromium/Firefox tabs.
        dedicated = [p for p in candidates if self._is_dedicated_player(p["busName"])]
        if dedicated:
            target = dedicated[0]
            if self._call_bus_method(target["busName"], "Play"):
                self._active_bus_name = target["busName"]
                QTimer.singleShot(350, self._refresh_mpris)
                # Verify if Strawberry actually started playing; fallback to CLI flag if needed.
                if "strawberry" in target["busName"].lower() and shutil.which("strawberry"):
                    time.sleep(0.25)
                    self._refresh_mpris()
                    if self._status != "Playing":
                        subprocess.Popen(["strawberry", "--play"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
                        QTimer.singleShot(600, self._refresh_mpris)
                return True, f"Reproduciendo en {target['label']}."

        # If Strawberry is running (just launched) or installed and no dedicated MPRIS player answered:
        if shutil.which("strawberry") and self._is_proc_running("strawberry"):
            subprocess.Popen(["strawberry", "--play"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
            QTimer.singleShot(700, self._refresh_mpris)
            return True, "Reproduciendo en Strawberry."

        if candidates:
            target = candidates[0]
            if not self._is_browser_player(target["busName"]) or target["status"] == "Paused":
                if self._call_bus_method(target["busName"], "Play"):
                    self._active_bus_name = target["busName"]
                    QTimer.singleShot(350, self._refresh_mpris)
                    return True, f"Reproduciendo en {target['label']}."

        if shutil.which("strawberry"):
            spawn_cmd = ["systemd-run", "--user", "--collect", "--quiet", "--", "strawberry", "--play"] if shutil.which("systemd-run") else ["strawberry", "--play"]
            subprocess.Popen(spawn_cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
            QTimer.singleShot(1400, self._refresh_mpris)
            return True, "Abriendo y reproduciendo en Strawberry."

        return False, "No hay reproductor de música activo."

    def pauseMusic(self) -> tuple[bool, str]:
        """Pauses any currently playing MPRIS player immediately."""
        self._refresh_mpris()
        playing = [p for p in self._players if p["status"] == "Playing"]
        if not playing:
            if shutil.which("strawberry") and self._is_proc_running("strawberry"):
                subprocess.Popen(["strawberry", "--pause"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
                return True, "Reproducción en pausa."
            return False, "No hay música reproduciéndose."
        ok_any = False
        labels = []
        for p in playing:
            if self._call_bus_method(p["busName"], "Pause"):
                ok_any = True
                labels.append(p["label"])
        QTimer.singleShot(250, self._refresh_mpris)
        if ok_any:
            return True, f"Música en pausa ({', '.join(labels)})."
        return False, "No se pudo pausar el reproductor."

    @pyqtSlot()
    def nextTrack(self) -> None:
        self._mpris_call("Next")

    @pyqtSlot()
    def prevTrack(self) -> None:
        self._mpris_call("Previous")

    @pyqtSlot()
    def stop(self) -> None:
        self._mpris_call("Stop")

    @pyqtSlot(int)
    def setVolume(self, percent: int) -> None:
        clamped = max(0, min(100, int(percent)))
        self._volume_percent = clamped
        self._pending_vol = clamped
        self.audioChanged.emit()
        self._vol_debounce.start()

    def _flush_volume(self) -> None:
        if self._pending_vol is None:
            return
        val = self._pending_vol
        self._pending_vol = None
        self._run_wpctl_async(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", f"{val / 100.0:.2f}"])

    @pyqtSlot(int)
    def adjustVolume(self, delta: int) -> None:
        target = max(0, min(100, self._volume_percent + int(delta)))
        self.setVolume(target)

    @pyqtSlot()
    def toggleMute(self) -> None:
        self._run_wpctl_async(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])

    @pyqtSlot(int)
    def setMicVolume(self, percent: int) -> None:
        clamped = max(0, min(100, int(percent)))
        self._mic_percent = clamped
        self._pending_mic = clamped
        self.audioChanged.emit()
        self._mic_debounce.start()

    def _flush_mic(self) -> None:
        if self._pending_mic is None:
            return
        val = self._pending_mic
        self._pending_mic = None
        self._run_wpctl_async(["wpctl", "set-volume", "@DEFAULT_AUDIO_SOURCE@", f"{val / 100.0:.2f}"])

    @pyqtSlot()
    def toggleMicMute(self) -> None:
        self._run_wpctl_async(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"])

    def _run_wpctl_async(self, args: list[str]) -> None:
        def worker() -> None:
            try:
                subprocess.run(args, capture_output=True, text=True, timeout=1.5, check=False)
                self._refresh_audio_async()
            except Exception as exc:
                self.notice.emit("error", f"Error PipeWire: {exc}")

        threading.Thread(target=worker, daemon=True).start()
