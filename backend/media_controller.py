"""MPRIS D-Bus media player and non-blocking PipeWire (wpctl) audio controller."""

from __future__ import annotations

import re
import subprocess
import threading

from PyQt6.QtCore import QObject, QTimer, pyqtProperty, pyqtSignal, pyqtSlot

try:
    import dbus
except ImportError:  # pragma: no cover
    dbus = None


_VOL_RE = re.compile(r"Volume:\s*([0-9.]+)(\s*\[MUTED\])?")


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
        if selected is None:
            selected = next((p for p in found if p["status"] == "Playing"), found[0])
        elif selected["status"] != "Playing":
            playing = next((p for p in found if p["status"] == "Playing"), None)
            if playing is not None:
                selected = playing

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
