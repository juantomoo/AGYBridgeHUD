"""Native KDE Plasma (Wayland) integrations: Spectacle, KWin virtual desktops, and KDE Connect."""

from __future__ import annotations

import shutil
import subprocess
import threading
import time
from pathlib import Path

from PyQt6.QtCore import QObject, QTimer, pyqtProperty, pyqtSignal, pyqtSlot

from backend.voice_sounds import CAPTURES_DIR


class KdeIntegration(QObject):
    """Provides Spectacle screenshot-to-AGY, KWin desktop controls, and KDE Connect actions."""

    stateChanged = pyqtSignal()
    captureReady = pyqtSignal(str)  # absolute PNG path
    notice = pyqtSignal(str, str)

    def __init__(self, device_ctrl, agy_bridge, debug_bus=None, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._device = device_ctrl
        self._agy = agy_bridge
        self._debug = debug_bus
        self._lock = threading.Lock()

        self._desktop_current: int = 1
        self._desktop_count: int = 1
        self._showing_desktop: bool = False
        self._kdeconnect_devices: list[dict] = []
        self._last_capture_path: str = ""
        self._capture_busy: bool = False

        self.refresh()
        self._timer = QTimer(self)
        self._timer.setInterval(12000)
        self._timer.timeout.connect(self.refresh)
        self._timer.start()

    def _dlog(self, level: str, msg: str) -> None:
        if self._debug is not None:
            self._debug.log(level, "KDE", msg)

    @staticmethod
    def _run(cmd: list[str], timeout: float = 4.0) -> tuple[int, str, str]:
        try:
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, check=False)
            return res.returncode, (res.stdout or "").strip(), (res.stderr or "").strip()
        except FileNotFoundError:
            return 127, "", f"No encontrado: {cmd[0]}"
        except subprocess.TimeoutExpired:
            return 124, "", f"Timeout: {cmd[0]}"
        except Exception as exc:
            return 1, "", str(exc)

    @staticmethod
    def parse_kdeconnect_output(raw: str) -> list[dict]:
        """Parses `kdeconnect-cli -a --id-name-only` lines into [{id, name}]."""
        devices: list[dict] = []
        for line in (raw or "").splitlines():
            clean = line.strip()
            if not clean or clean.startswith("0 ") or "encontrados" in clean.lower():
                continue
            # Format: "<id>: <name>" or "<id> <name>"
            if ":" in clean:
                dev_id, name = clean.split(":", 1)
            else:
                parts = clean.split(None, 1)
                if len(parts) < 2:
                    continue
                dev_id, name = parts[0], parts[1]
            dev_id = dev_id.strip().lstrip("- ").strip()
            name = name.strip()
            if dev_id and name:
                devices.append({"id": dev_id, "name": name})
        return devices

    @staticmethod
    def prune_captures(max_keep: int = 10) -> None:
        if not CAPTURES_DIR.is_dir():
            return
        files = sorted(CAPTURES_DIR.glob("capture_*.png"), key=lambda p: p.stat().st_mtime, reverse=True)
        for stale in files[max_keep:]:
            stale.unlink(missing_ok=True)

    # ---------- Properties ----------
    @pyqtProperty(bool, constant=True)
    def spectacleAvailable(self) -> bool:
        return shutil.which("spectacle") is not None

    @pyqtProperty(bool, constant=True)
    def kdeConnectAvailable(self) -> bool:
        return shutil.which("kdeconnect-cli") is not None

    @pyqtProperty(int, notify=stateChanged)
    def desktopCurrent(self) -> int:
        return self._desktop_current

    @pyqtProperty(int, notify=stateChanged)
    def desktopCount(self) -> int:
        return self._desktop_count

    @pyqtProperty(bool, notify=stateChanged)
    def showingDesktop(self) -> bool:
        return self._showing_desktop

    @pyqtProperty("QVariantList", notify=stateChanged)
    def kdeConnectDevices(self) -> list[dict]:
        return self._kdeconnect_devices

    @pyqtProperty(str, notify=stateChanged)
    def lastCapturePath(self) -> str:
        return self._last_capture_path

    @pyqtProperty(bool, notify=stateChanged)
    def captureBusy(self) -> bool:
        return self._capture_busy

    # ---------- Refresh ----------
    @pyqtSlot()
    def refresh(self) -> None:
        def worker() -> None:
            cur = self._desktop_current
            cnt = self._desktop_count
            showing = self._showing_desktop
            devs = self._kdeconnect_devices

            if shutil.which("qdbus-qt6"):
                rc, out, _ = self._run(["qdbus-qt6", "org.kde.KWin", "/KWin", "org.kde.KWin.currentDesktop"], timeout=2.0)
                if rc == 0 and out.isdigit():
                    cur = int(out)
                rc, out, _ = self._run(["qdbus-qt6", "org.kde.KWin", "/VirtualDesktopManager", "org.kde.KWin.VirtualDesktopManager.count"], timeout=2.0)
                if rc == 0 and out.isdigit():
                    cnt = max(1, int(out))
                rc, out, _ = self._run(["qdbus-qt6", "org.kde.KWin", "/KWin", "org.kde.KWin.showingDesktop"], timeout=2.0)
                if rc == 0:
                    showing = out.lower() == "true"

            if shutil.which("kdeconnect-cli"):
                rc, out, _ = self._run(["kdeconnect-cli", "-a", "--id-name-only"], timeout=3.0)
                if rc == 0:
                    devs = self.parse_kdeconnect_output(out)

            with self._lock:
                changed = (
                    cur != self._desktop_current
                    or cnt != self._desktop_count
                    or showing != self._showing_desktop
                    or devs != self._kdeconnect_devices
                )
                self._desktop_current = cur
                self._desktop_count = cnt
                self._showing_desktop = showing
                self._kdeconnect_devices = devs

            if changed:
                try:
                    self.stateChanged.emit()
                except RuntimeError:
                    pass

        threading.Thread(target=worker, daemon=True).start()

    # ---------- KWin Wayland ----------
    @pyqtSlot()
    def nextDesktop(self) -> None:
        self._kwin_call("org.kde.KWin.nextDesktop", "Escritorio siguiente")

    @pyqtSlot()
    def prevDesktop(self) -> None:
        self._kwin_call("org.kde.KWin.previousDesktop", "Escritorio anterior")

    @pyqtSlot(int)
    def setDesktop(self, num: int) -> None:
        target = max(1, min(max(1, self._desktop_count), int(num)))
        def worker() -> None:
            rc, _, err = self._run(["qdbus-qt6", "org.kde.KWin", "/KWin", "org.kde.KWin.setCurrentDesktop", str(target)], timeout=2.5)
            if rc == 0:
                self._dlog("OK", f"KWin escritorio -> {target}")
            else:
                self.notice.emit("warn", f"KWin: {err or 'error'}")
            self.refresh()
        threading.Thread(target=worker, daemon=True).start()

    @pyqtSlot()
    def toggleShowDesktop(self) -> None:
        target = "false" if self._showing_desktop else "true"
        def worker() -> None:
            rc, _, err = self._run(["qdbus-qt6", "org.kde.KWin", "/KWin", "org.kde.KWin.showDesktop", target], timeout=2.5)
            if rc == 0:
                self._dlog("OK", f"KWin showDesktop -> {target}")
            else:
                self.notice.emit("warn", f"KWin: {err or 'error'}")
            self.refresh()
        threading.Thread(target=worker, daemon=True).start()

    def _kwin_call(self, method: str, label: str) -> None:
        def worker() -> None:
            rc, _, err = self._run(["qdbus-qt6", "org.kde.KWin", "/KWin", method], timeout=2.5)
            if rc == 0:
                self._dlog("OK", label)
            else:
                self.notice.emit("warn", f"KWin: {err or 'error'}")
            self.refresh()
        threading.Thread(target=worker, daemon=True).start()

    # ---------- Spectacle ----------
    @pyqtSlot(str, bool)
    def captureScreenshot(self, mode: str = "region", send_to_agy: bool = False) -> None:
        if not self.spectacleAvailable:
            self.notice.emit("error", "Spectacle no está instalado")
            return
        if self._capture_busy:
            return
        flag_map = {"region": "-r", "active": "-a", "fullscreen": "-f", "current": "-m"}
        flag = flag_map.get(mode, "-r")
        CAPTURES_DIR.mkdir(parents=True, exist_ok=True)
        out_path = CAPTURES_DIR / f"capture_{time.strftime('%Y%m%d_%H%M%S')}.png"
        self._capture_busy = True
        self.stateChanged.emit()

        def worker() -> None:
            try:
                cmd = ["spectacle", "-b", "-n", flag, "-c", "-o", str(out_path)]
                rc, _, err = self._run(cmd, timeout=45.0)
                ok = rc == 0 and out_path.is_file()
                if ok:
                    self.prune_captures(10)
                    self._last_capture_path = str(out_path)
                    self._dlog("OK", f"Captura guardada y copiada: {out_path.name}")
                    if send_to_agy:
                        self.captureReady.emit(str(out_path))
                    else:
                        self.notice.emit("ok", f"Captura copiada al portapapeles ({out_path.name})")
                else:
                    self._dlog("WARN", f"Captura cancelada o fallida (rc={rc}): {err}")
                    self.notice.emit("info", "Captura cancelada")
            finally:
                self._capture_busy = False
                try:
                    self.stateChanged.emit()
                except RuntimeError:
                    pass

        threading.Thread(target=worker, daemon=True).start()

    @pyqtSlot()
    def sendLastCaptureToAgy(self) -> None:
        if not self._last_capture_path or not Path(self._last_capture_path).is_file():
            self.notice.emit("warn", "Aún no hay una captura reciente")
            return
        self.captureReady.emit(self._last_capture_path)

    # ---------- KDE Connect ----------
    @pyqtSlot(str)
    def pingDevice(self, device_id: str) -> None:
        dev = (device_id or "").strip()
        if not dev:
            return
        def worker() -> None:
            rc, _, err = self._run(["kdeconnect-cli", "-d", dev, "--ping-msg", "Ping desde AGY Bridge HUD"], timeout=5.0)
            self.notice.emit("ok" if rc == 0 else "error", "Ping enviado" if rc == 0 else f"KDE Connect: {err or 'error'}")
        threading.Thread(target=worker, daemon=True).start()

    @pyqtSlot(str)
    def ringDevice(self, device_id: str) -> None:
        dev = (device_id or "").strip()
        if not dev:
            return
        def worker() -> None:
            rc, _, err = self._run(["kdeconnect-cli", "-d", dev, "--ring"], timeout=5.0)
            self.notice.emit("ok" if rc == 0 else "error", "Timbre enviado" if rc == 0 else f"KDE Connect: {err or 'error'}")
        threading.Thread(target=worker, daemon=True).start()

    @pyqtSlot(str)
    def sendClipboardToDevice(self, device_id: str) -> None:
        dev = (device_id or "").strip()
        if not dev:
            return
        text = self._device.readClipboard()
        if not text:
            self.notice.emit("warn", "Portapapeles vacío")
            return
        def worker() -> None:
            rc, _, err = self._run(["kdeconnect-cli", "-d", dev, "--share-text", text[:4000]], timeout=6.0)
            self.notice.emit("ok" if rc == 0 else "error", "Portapapeles enviado al dispositivo" if rc == 0 else f"KDE Connect: {err or 'error'}")
        threading.Thread(target=worker, daemon=True).start()

    def status_dict(self) -> dict:
        return {
            "spectacleAvailable": self.spectacleAvailable,
            "kdeConnectAvailable": self.kdeConnectAvailable,
            "desktopCurrent": self._desktop_current,
            "desktopCount": self._desktop_count,
            "showingDesktop": self._showing_desktop,
            "kdeConnectDevices": self._kdeconnect_devices,
            "lastCapturePath": self._last_capture_path,
        }
