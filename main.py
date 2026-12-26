#!/usr/bin/env python3
"""Entry point for AGY Bridge HUD (PyQt6 + QML) with live DebugBus, safe hot-reload, and JSON IPC."""

from __future__ import annotations

import json
import os
import sys
import time
from pathlib import Path

from PyQt6.QtCore import (
    QFileSystemWatcher,
    QObject,
    QTimer,
    QUrl,
    QtMsgType,
    pyqtProperty,
    pyqtSignal,
    pyqtSlot,
    qInstallMessageHandler,
)
from PyQt6.QtGui import QGuiApplication
from PyQt6.QtNetwork import QLocalServer, QLocalSocket
from PyQt6.QtQml import QQmlApplicationEngine, QQmlComponent
from PyQt6.QtQuick import QQuickWindow  # noqa: F401 - enables grabWindow() on QML Window

from backend.agy_bridge import AgyBridge
from backend.app_launcher import AppLauncher
from backend.debug_bus import DebugBus
from backend.device_control import DeviceControl
from backend.icon_provider import SystemIconProvider
from backend.kde_integration import KdeIntegration
from backend.media_controller import MediaController
from backend.system_monitor import SystemMonitor
from backend.voice_assistant import VoiceAssistant


ROOT_DIR = Path(__file__).resolve().parent
IPC_NAME = os.environ.get("AGY_HUD_IPC", "agy-bridge-hud-ipc")
MAX_IPC_BYTES = 65536

_TAB_MAP = {
    "0": 0, "puente": 0, "bridge": 0, "cr-01": 0,
    "1": 1, "agy": 1, "agy-bridge": 1, "ag-02": 1, "consola": 1, "console": 1, "mcp": 1, "plugins": 1, "remoto": 1, "conv": 1,
    "2": 2, "sistema": 2, "system": 2, "sy-03": 2,
    "3": 3, "debug": 3, "logs": 3, "db-04": 3,
    "4": 4, "voz": 4, "voice": 4, "xisqua": 4, "vz-05": 4,
}


class BridgeHost(QObject):
    """Owns QML engine lifecycle, safe hot-reload, visibility throttling, snapshots, and self-test."""

    autoReloadChanged = pyqtSignal()
    notice = pyqtSignal(str, str)

    def __init__(
        self,
        app: QGuiApplication,
        engine: QQmlApplicationEngine,
        qml_path: Path,
        debug_bus: DebugBus,
        sys_mon: SystemMonitor,
        media_ctrl: MediaController,
        agy_bridge: AgyBridge,
        app_launcher: AppLauncher,
        device_ctrl: DeviceControl,
        voice_ctrl: VoiceAssistant,
        kde_ctrl: KdeIntegration,
        parent: QObject | None = None,
    ) -> None:
        super().__init__(parent)
        self._app = app
        self._engine = engine
        self._qml_path = qml_path
        self._debug = debug_bus
        self._sys_mon = sys_mon
        self._media = media_ctrl
        self._agy = agy_bridge
        self._launcher = app_launcher
        self._device = device_ctrl
        self._voice = voice_ctrl
        self._kde = kde_ctrl
        self._window = None
        self._auto_reload = False
        self._recent_qml_errors: list[str] = []

        self._watcher = QFileSystemWatcher(self)
        self._reload_timer = QTimer(self)
        self._reload_timer.setSingleShot(True)
        self._reload_timer.setInterval(260)
        self._reload_timer.timeout.connect(self.reloadQml)
        self._watcher.fileChanged.connect(self._on_qml_file_changed)

    @pyqtProperty(bool, notify=autoReloadChanged)
    def autoReload(self) -> bool:
        return self._auto_reload

    @pyqtSlot(bool)
    def setAutoReload(self, enabled: bool) -> None:
        val = bool(enabled)
        if val == self._auto_reload:
            return
        self._auto_reload = val
        if val:
            self._watch_qml_files()
            self._debug.log("INFO", "HOT", "Auto-reload QML activado")
            self.notice.emit("ok", "Auto-reload QML activado")
        else:
            files = self._watcher.files()
            if files:
                self._watcher.removePaths(files)
            self._debug.log("INFO", "HOT", "Auto-reload QML desactivado")
            self.notice.emit("ok", "Auto-reload QML desactivado")
        self.autoReloadChanged.emit()

    @pyqtSlot(bool, int)
    def setWindowActivity(self, visible: bool, tab: int) -> None:
        self._sys_mon.setActivity(visible, int(tab) == 2)
        self._media.setVisible(visible)
        self._device.setVisible(visible)
        self._agy.setVisible(visible)

    @pyqtSlot()
    def requestQuit(self) -> None:
        self._debug.log("INFO", "SHUTDOWN", "Cerrando AGY Bridge HUD limpiamente")
        self._voice.shutdown()
        self._agy.shutdown()
        qInstallMessageHandler(None)
        if self._window is not None:
            win = self._window
            self._window = None
            try:
                win.hide()
                win.close()
                win.destroy()
                win.deleteLater()
            except Exception:
                pass
        self._app.quit()

    def teardown(self) -> None:
        """Destroys QML engine before Python frees context property objects (prevents null TypeErrors)."""
        qInstallMessageHandler(None)
        if self._window is not None:
            win = self._window
            self._window = None
            try:
                win.hide()
                win.close()
                win.destroy()
            except Exception:
                pass
        if self._engine is not None:
            self._engine.clearComponentCache()
            self._engine.deleteLater()
            self._app.processEvents()
            self._engine = None

    def _watch_qml_files(self) -> None:
        qml_dir = self._qml_path.parent
        files = [str(p) for p in qml_dir.rglob("*.qml")]
        existing = self._watcher.files()
        if existing:
            self._watcher.removePaths(existing)
        if files:
            self._watcher.addPaths(files)

    def _on_qml_file_changed(self, path: str) -> None:
        if path and Path(path).exists() and path not in self._watcher.files():
            self._watcher.addPath(path)
        self._debug.log("INFO", "HOT", f"Cambio detectado: {Path(path).name}")
        self._reload_timer.start()

    def load_initial(self) -> bool:
        self._recent_qml_errors.clear()
        self._engine.load(QUrl.fromLocalFile(str(self._qml_path)))
        roots = self._engine.rootObjects()
        if not roots:
            self._debug.log("ERROR", "QML", "No se pudo cargar Main.qml")
            return False
        self._window = roots[0]
        self.setWindowActivity(bool(self._window.isVisible()), int(self._window.property("currentTab") or 0))
        self._debug.log("OK", "QML", "Interfaz principal cargada")
        return True

    def record_qml_error(self, msg: str) -> None:
        self._recent_qml_errors.append(msg)
        if len(self._recent_qml_errors) > 100:
            self._recent_qml_errors = self._recent_qml_errors[-50:]

    @property
    def window(self):
        return self._window

    @pyqtSlot(result="QVariantMap")
    def reloadQml(self) -> dict:
        """Validates Main.qml via QQmlComponent BEFORE replacing the active window."""
        self._recent_qml_errors.clear()
        self._engine.clearComponentCache()
        comp = QQmlComponent(self._engine, QUrl.fromLocalFile(str(self._qml_path)))
        if comp.isError():
            errs = [e.toString() for e in comp.errors()]
            for err in errs:
                self._debug.log("QML", "HOT", err)
            self._debug.log("ERROR", "HOT", f"Recarga abortada: {len(errs)} errores (ventana actual preservada)")
            self.notice.emit("error", f"QML inválido ({len(errs)} errores) — ventana preservada")
            return {"ok": False, "errors": errs, "preserved": True}

        new_win = comp.create(self._engine.rootContext())
        if new_win is None or comp.isError():
            errs = [e.toString() for e in comp.errors()]
            self._debug.log("ERROR", "HOT", f"No se pudo instanciar Main.qml ({len(errs)} errores)")
            return {"ok": False, "errors": errs, "preserved": True}

        old_win = self._window
        prev_tab = 0
        prev_geom = None
        was_visible = True
        if old_win is not None:
            prev_tab = int(old_win.property("currentTab") or 0)
            prev_geom = (old_win.x(), old_win.y(), old_win.width(), old_win.height())
            was_visible = bool(old_win.isVisible())

        self._window = new_win
        self._window.setProperty("currentTab", prev_tab)
        if prev_geom is not None:
            self._window.setGeometry(*prev_geom)
        if not was_visible:
            self._window.hide()
        self.setWindowActivity(was_visible, prev_tab)

        if old_win is not None:
            old_win.close()
            old_win.deleteLater()

        if self._auto_reload:
            self._watch_qml_files()

        errs = list(self._recent_qml_errors)
        level = "WARN" if errs else "OK"
        self._debug.log(level, "HOT", f"QML recargado (tab={prev_tab}, avisos={len(errs)})")
        self.notice.emit("warn" if errs else "ok", f"QML recargado ({len(errs)} avisos)")
        return {"ok": len(errs) == 0, "tab": prev_tab, "errors": errs}

    @pyqtSlot()
    def takeSnapshot(self) -> None:
        path = ROOT_DIR / "logs" / "snapshot.png"
        res = self.capture_snapshot(str(path))
        if res.get("ok"):
            self.notice.emit("ok", f"Captura guardada: {path.name}")
        else:
            self.notice.emit("error", f"Snapshot: {res.get('error')}")

    def capture_snapshot(self, path: str) -> dict:
        if self._window is None:
            return {"ok": False, "error": "Ventana no disponible"}
        try:
            img = self._window.grabWindow()
            out = Path(path).expanduser()
            out.parent.mkdir(parents=True, exist_ok=True)
            ok = img.save(str(out))
            self._debug.log("OK" if ok else "ERROR", "SNAP", f"{out} ({img.width()}x{img.height()})")
            return {"ok": bool(ok), "path": str(out), "width": img.width(), "height": img.height()}
        except Exception as exc:
            self._debug.log("ERROR", "SNAP", str(exc))
            return {"ok": False, "error": str(exc)}

    def build_status(self) -> dict:
        return {
            "ok": True,
            "window": {
                "visible": bool(self._window.isVisible()) if self._window else False,
                "tab": int(self._window.property("currentTab") or 0) if self._window else -1,
                "autoReload": self._auto_reload,
                "alwaysOnTop": self._agy.alwaysOnTop,
            },
            "system": {
                "cpuPercent": self._sys_mon.cpuPercent,
                "ramPercent": self._sys_mon.ramPercent,
                "ramUsedGb": self._sys_mon.ramUsedGb,
                "diskPercent": self._sys_mon.diskPercent,
                "cpuTemp": self._sys_mon.cpuTemp,
                "gpuTemp": self._sys_mon.gpuTemp,
                "nvmeTemp": self._sys_mon.nvmeTemp,
                "batteryPercent": self._sys_mon.batteryPercent,
                "loadAvg": self._sys_mon.loadAvg,
            },
            "device": self._device.status_dict(),
            "kde": self._kde.status_dict(),
            "media": {
                "player": self._media.activePlayer,
                "playersCount": len(self._media.players),
                "status": self._media.status,
                "title": self._media.title,
                "volume": self._media.volumePercent,
                "muted": self._media.muted,
                "mic": self._media.micPercent,
                "micMuted": self._media.micMuted,
            },
            "voice": self._voice.status_dict(),
            "agy": {
                "version": self._agy.agyVersion,
                "usagePercent": self._agy.usagePercent,
                "usageReset": self._agy.usageReset,
                "accountEmail": self._agy.accountEmail,
                "signedIn": self._agy.signedIn,
                "authBusy": self._agy.authBusy,
                "quotaExhausted": self._agy.quotaExhausted,
                "quotaMessage": self._agy.quotaMessage,
                "antigravityRunning": self._agy.antigravityRunning,
                "busy": self._agy.busy,
                "model": self._agy.activeModel,
                "effort": self._agy.activeEffort,
                "mode": self._agy.activeMode,
                "permissionMode": self._agy.permissionMode,
                "activeAgent": self._agy.activeAgent,
                "activeProject": self._agy.activeProject,
                "resumeEnabled": self._agy.resumeEnabled,
                "lastConversationId": self._agy.lastConversationId,
                "criticalPending": self._agy.criticalPending,
                "mcpEnabled": self._agy.mcpEnabledCount,
                "mcpTotal": len(self._agy.mcpServers),
                "pluginsEnabled": self._agy.pluginsEnabledCount,
                "pluginsTotal": len(self._agy.plugins),
                "conversationsCount": len(self._agy.conversations),
                "serverStatus": self._agy.serverStatus,
                "remoteStatus": self._agy.remoteStatus,
            },
            "debug": {
                "entries": self._debug.entryCount,
                "errors": self._debug.errorCount,
                "qmlErrors": self._debug.qmlErrorCount,
                "logPath": self._debug.logPath,
            },
        }

    @pyqtSlot(result="QVariantMap")
    def runSelfTest(self) -> dict:
        checks = {
            "qmlLoaded": self._window is not None,
            "sysMon": self._sys_mon.ramTotalGb > 0,
            "appsLoaded": len(self._launcher.apps) > 0,
            "systemAppsLoaded": self._launcher.systemAppsCount > 0,
            "missionsLoaded": len(self._device.missions) > 0,
            "powerDevilBrightness": self._device.brightnessAvailable,
            "btAvailable": self._device.btAvailable,
            "agyVersionKnown": self._agy.agyVersion not in ("", "--"),
            "mcpLoaded": len(self._agy.mcpServers) > 0,
            "pluginsLoaded": len(self._agy.plugins) > 0,
            "voiceModelReady": self._voice.modelReady,
            "zeroQmlErrors": self._debug.qmlErrorCount == 0,
        }
        all_ok = all(checks.values())
        failed = [k for k, v in checks.items() if not v]
        self._debug.log(
            "OK" if all_ok else "WARN",
            "TEST",
            "Auto-test OK" if all_ok else f"Auto-test pendientes: {', '.join(failed)}",
        )
        self.notice.emit("ok" if all_ok else "warn", "Auto-test OK" if all_ok else f"Fallos: {', '.join(failed)}")
        return {"ok": all_ok, "checks": checks, "failed": failed, "totalErrors": self._debug.errorCount}


def _send_simple_ipc(command: str) -> bool:
    sock = QLocalSocket()
    sock.connectToServer(IPC_NAME)
    if not sock.waitForConnected(250):
        return False
    sock.write((command + "\n").encode("utf-8"))
    sock.flush()
    if sock.state() == QLocalSocket.LocalSocketState.ConnectedState and sock.bytesToWrite() > 0:
        sock.waitForBytesWritten(250)
    sock.disconnectFromServer()
    return True


def _parse_int(value, lo: int, hi: int, name: str) -> tuple[int | None, str]:
    try:
        parsed = int(value)
    except (TypeError, ValueError):
        return None, f"Valor numérico inválido para {name}: {value!r}"
    return max(lo, min(hi, parsed)), ""


def main() -> int:
    os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")

    toggle_mode = "--toggle" in sys.argv
    if _send_simple_ipc("toggle" if toggle_mode else "show"):
        return 0

    app = QGuiApplication(sys.argv)
    app.setApplicationName("AGY Bridge HUD")
    app.setOrganizationName("AGYBridge")
    app.setDesktopFileName("agy-bridge-hud")
    app.setQuitOnLastWindowClosed(False)

    debug_bus = DebugBus(ROOT_DIR / "logs" / "bridge.log")
    host_ref: dict[str, BridgeHost | None] = {"host": None}

    def qt_msg_handler(mode: QtMsgType, _ctx, message: str) -> None:
        if mode in (QtMsgType.QtWarningMsg, QtMsgType.QtCriticalMsg, QtMsgType.QtFatalMsg):
            # Ignore benign SVG filter warnings from external user icon themes (e.g. GothZen SVGs).
            if "Could not add child element to parent element" in message or "qt.svg:" in message:
                return
            lvl = "ERROR" if mode in (QtMsgType.QtCriticalMsg, QtMsgType.QtFatalMsg) else "QML"
            debug_bus.log(lvl, "QT", message)
            if host_ref["host"] is not None:
                host_ref["host"].record_qml_error(message)

    qInstallMessageHandler(qt_msg_handler)
    app.aboutToQuit.connect(lambda: qInstallMessageHandler(None))

    QLocalServer.removeServer(IPC_NAME)
    server = QLocalServer()
    server.listen(IPC_NAME)

    sys_mon = SystemMonitor()
    media_ctrl = MediaController()
    agy_bridge = AgyBridge(ROOT_DIR / "config" / "settings.json", debug_bus=debug_bus)
    app_launcher = AppLauncher(ROOT_DIR / "config" / "apps.json")
    device_ctrl = DeviceControl(
        ROOT_DIR / "config" / "missions.json",
        media_ctrl,
        app_launcher,
        sys_mon,
        debug_bus,
    )
    voice_ctrl = VoiceAssistant(
        ROOT_DIR / "config" / "voice.json",
        agy_bridge,
        media_ctrl,
        device_ctrl,
        app_launcher,
        sys_mon,
        debug_bus,
    )
    kde_ctrl = KdeIntegration(device_ctrl, agy_bridge, debug_bus=debug_bus)

    sys_mon.notice.connect(lambda lvl, msg: debug_bus.log("ERROR" if lvl == "error" else ("WARN" if lvl == "warn" else "INFO"), "SYS", msg))
    media_ctrl.notice.connect(lambda lvl, msg: debug_bus.log("ERROR" if lvl == "error" else ("WARN" if lvl == "warn" else "INFO"), "MEDIA", msg))
    agy_bridge.notice.connect(lambda lvl, msg: debug_bus.log("ERROR" if lvl == "error" else ("WARN" if lvl == "warn" else "INFO"), "AGY", msg))
    app_launcher.notice.connect(lambda lvl, msg: debug_bus.log("ERROR" if lvl == "error" else ("WARN" if lvl == "warn" else "INFO"), "APP", msg))
    kde_ctrl.notice.connect(lambda lvl, msg: debug_bus.log("ERROR" if lvl == "error" else ("WARN" if lvl == "warn" else "INFO"), "KDE", msg))

    engine = QQmlApplicationEngine()
    icon_provider = SystemIconProvider()
    engine.addImageProvider("sysicon", icon_provider)
    qml_path = ROOT_DIR / "qml" / "Main.qml"
    host = BridgeHost(app, engine, qml_path, debug_bus, sys_mon, media_ctrl, agy_bridge, app_launcher, device_ctrl, voice_ctrl, kde_ctrl)
    host_ref["host"] = host

    def _on_capture_ready(png_path: str) -> None:
        win = host.window
        if win is not None:
            win.show()
            win.raise_()
            win.requestActivate()
            win.setProperty("currentTab", 1)
            win.setProperty("activeModule", 1)
        prompt = f"Analiza brevemente esta captura de pantalla guardada en: {png_path}"
        agy_bridge.sendPrompt(prompt)

    kde_ctrl.captureReady.connect(_on_capture_ready)

    def _on_voice_kde_action(action: str) -> None:
        if action == "capture_analyze":
            kde_ctrl.captureScreenshot("region", True)
        elif action == "desktop_next":
            kde_ctrl.nextDesktop()
        elif action == "desktop_prev":
            kde_ctrl.prevDesktop()
        elif action == "show_desktop":
            kde_ctrl.toggleShowDesktop()

    voice_ctrl.kdeActionRequested.connect(_on_voice_kde_action)

    def _on_voice_hud_request(action: str, tab_idx: int) -> None:
        win = host.window
        if win is None:
            return
        if action == "hide":
            win.hide()
        else:
            win.show()
            win.raise_()
            win.requestActivate()
            win.setProperty("currentTab", tab_idx)

    voice_ctrl.hudRequested.connect(_on_voice_hud_request)

    ctx = engine.rootContext()
    ctx.setContextProperty("sysMon", sys_mon)
    ctx.setContextProperty("mediaCtrl", media_ctrl)
    ctx.setContextProperty("agyBridge", agy_bridge)
    ctx.setContextProperty("appLauncher", app_launcher)
    ctx.setContextProperty("deviceCtrl", device_ctrl)
    ctx.setContextProperty("voiceCtrl", voice_ctrl)
    ctx.setContextProperty("kdeCtrl", kde_ctrl)
    ctx.setContextProperty("debugBus", debug_bus)
    ctx.setContextProperty("bridgeHost", host)

    if not host.load_initial():
        return 1

    if "--auto-reload" in sys.argv:
        host.setAutoReload(True)

    def dispatch_ipc(raw: str) -> dict:
        text = raw.strip()
        if not text:
            return {"ok": False, "error": "Comando vacío"}

        if not text.startswith("{"):
            payload = {"cmd": text}
        else:
            try:
                payload = json.loads(text)
            except json.JSONDecodeError as exc:
                return {"ok": False, "error": f"JSON inválido: {exc}"}

        cmd = str(payload.get("cmd", "")).lower()
        win = host.window
        debug_bus.log("IPC", "CLI", f"cmd={cmd}")

        if cmd == "ping":
            return {"ok": True, "pong": True}
        if cmd == "status":
            return host.build_status()
        if cmd == "selftest":
            return host.runSelfTest()
        if cmd == "show" and win:
            win.show(); win.raise_(); win.requestActivate()
            return {"ok": True}
        if cmd == "hide" and win:
            win.hide()
            return {"ok": True}
        if cmd == "toggle" and win:
            if win.isVisible() and win.isActive():
                win.hide()
                return {"ok": True, "visible": False}
            win.show(); win.raise_(); win.requestActivate()
            return {"ok": True, "visible": True}
        if cmd == "pin":
            enabled = str(payload.get("value", "on")).lower() in ("on", "true", "1", "yes")
            agy_bridge.setAlwaysOnTop(enabled)
            return {"ok": True, "alwaysOnTop": agy_bridge.alwaysOnTop}
        if cmd == "quit":
            QTimer.singleShot(80, host.requestQuit)
            return {"ok": True, "quitting": True}
        if cmd == "tab" and win:
            val = str(payload.get("value", "")).lower()
            if val not in _TAB_MAP:
                return {"ok": False, "error": f"Tab inválida: {val}"}
            win.setProperty("currentTab", _TAB_MAP[val])
            return {"ok": True, "tab": _TAB_MAP[val]}
        if cmd == "module" and win:
            idx, err = _parse_int(payload.get("value", 0), 0, 8, "module")
            if err:
                return {"ok": False, "error": err}
            win.setProperty("activeModule", idx)
            return {"ok": True, "module": idx}
        if cmd == "reload":
            return host.reloadQml()
        if cmd == "snapshot":
            path = str(payload.get("path") or (ROOT_DIR / "logs" / "snapshot.png"))
            return host.capture_snapshot(path)
        if cmd == "logs":
            limit, err = _parse_int(payload.get("limit", 40), 1, 400, "limit")
            if err:
                return {"ok": False, "error": err}
            since_seq, err = _parse_int(payload.get("since_seq", 0), 0, 10**9, "since_seq")
            if err:
                return {"ok": False, "error": err}
            entries = debug_bus.recent(limit=limit, level=str(payload.get("level", "ALL")), since_seq=since_seq)
            return {"ok": True, "entries": entries}
        if cmd == "clear-logs":
            debug_bus.clear()
            return {"ok": True}
        if cmd == "clipboard":
            return {"ok": True, "text": device_ctrl.readClipboard()}
        if cmd == "agy":
            prompt = str(payload.get("prompt", "")).strip()
            if not prompt:
                return {"ok": False, "error": "Prompt vacío"}
            agy_bridge.sendPromptForced(prompt, bool(payload.get("force", False)))
            return {"ok": True, "started": not agy_bridge.criticalPending, "criticalPending": agy_bridge.criticalPending, "reason": agy_bridge.criticalReason}
        if cmd == "agy-new":
            agy_bridge.newSession()
            return {"ok": True}
        if cmd == "agy-kill":
            agy_bridge.killActiveTask()
            return {"ok": True}
        if cmd == "agy-mode":
            agy_bridge.setMode(str(payload.get("value", "plan")))
            return {"ok": True, "mode": agy_bridge.activeMode}
        if cmd == "agy-perm":
            agy_bridge.setPermissionMode(str(payload.get("value", "auto")))
            return {"ok": True, "permissionMode": agy_bridge.permissionMode}
        if cmd == "agy-model":
            agy_bridge.setModel(str(payload.get("value", "")))
            return {"ok": True, "model": agy_bridge.activeModel, "effort": agy_bridge.activeEffort}
        if cmd == "agy-agent":
            agy_bridge.setAgent(str(payload.get("value", "")))
            return {"ok": True, "agent": agy_bridge.activeAgent}
        if cmd == "agy-project":
            agy_bridge.setProject(str(payload.get("value", "")))
            return {"ok": True, "project": agy_bridge.activeProject}
        if cmd == "agy-resume":
            agy_bridge.setResumeEnabled(str(payload.get("value", "")).lower() in ("on", "true", "1", "yes"))
            return {"ok": True, "resumeEnabled": agy_bridge.resumeEnabled}
        if cmd == "agy-auto":
            agy_bridge.setAutoApprove(str(payload.get("value", "")).lower() in ("on", "true", "1", "yes"))
            return {"ok": True, "permissionMode": agy_bridge.permissionMode}
        if cmd == "agy-auth":
            action = str(payload.get("action", "status")).lower()
            if action == "status":
                signed_in, email = agy_bridge.auth.refresh_sync()
                return {
                    "ok": True,
                    "signedIn": signed_in,
                    "accountEmail": email,
                    "quotaExhausted": agy_bridge.quotaExhausted,
                    "quotaMessage": agy_bridge.quotaMessage,
                }
            if action == "switch":
                agy_bridge.switchAccount(); return {"ok": True, "action": "switch"}
            if action == "login":
                agy_bridge.loginAccount(); return {"ok": True, "action": "login"}
            if action == "logout":
                agy_bridge.logoutAccount(); return {"ok": True, "action": "logout"}
            if action == "dismiss":
                agy_bridge.dismissQuotaAlert(); return {"ok": True, "action": "dismiss"}
            return {"ok": False, "error": f"Acción agy-auth inválida: {action}"}
        if cmd == "agy-server":
            action = str(payload.get("action", "status")).lower()
            if action not in ("start", "stop", "restart", "status"):
                return {"ok": False, "error": f"Acción agy-server inválida: {action}"}
            agy_bridge.serverAction(action)
            return {"ok": True, "action": action, "serverStatus": agy_bridge.serverStatus}
        if cmd == "agy-plugins":
            return {"ok": True, "plugins": agy_bridge.plugins}
        if cmd == "agy-plugin-toggle":
            agy_bridge.togglePlugin(str(payload.get("name", "")), bool(payload.get("enable", True)))
            return {"ok": True}
        if cmd == "agy-convs":
            return {"ok": True, "summary": agy_bridge.conversationsSummary, "conversations": agy_bridge.conversations}
        if cmd == "agy-compact":
            agy_bridge.compactConversations()
            return {"ok": True}
        if cmd == "agy-hub":
            agy_bridge.openAgyHub()
            return {"ok": True}
        if cmd == "agy-agentview":
            agy_bridge.openAgentView()
            return {"ok": True}
        if cmd == "mcp":
            action = str(payload.get("action", "list")).lower()
            if action == "list":
                return {"ok": True, "servers": agy_bridge.mcpServers}
            if action == "toggle":
                agy_bridge.toggleMcp(str(payload.get("name", "")), bool(payload.get("enable", True)))
                return {"ok": True}
        if cmd == "media":
            action = str(payload.get("action", "")).lower()
            val = payload.get("value")
            if action in ("play", "pause"):
                media_ctrl.playPause()
            elif action == "next":
                media_ctrl.nextTrack()
            elif action == "prev":
                media_ctrl.prevTrack()
            elif action == "stop":
                media_ctrl.stop()
            elif action == "cycle":
                media_ctrl.cyclePlayer()
            elif action == "mute":
                media_ctrl.toggleMute()
            elif action == "mic-mute":
                media_ctrl.toggleMicMute()
            elif action == "vol" and val is not None:
                lvl, err = _parse_int(val, 0, 100, "vol")
                if err:
                    return {"ok": False, "error": err}
                media_ctrl.setVolume(lvl)
            elif action == "mic" and val is not None:
                lvl, err = _parse_int(val, 0, 100, "mic")
                if err:
                    return {"ok": False, "error": err}
                media_ctrl.setMicVolume(lvl)
            else:
                return {"ok": False, "error": f"Acción media inválida: {action}"}
            return {"ok": True}
        if cmd == "device":
            action = str(payload.get("action", "")).lower()
            val = str(payload.get("value", ""))
            if action == "wifi":
                device_ctrl.setWifi(val.lower() in ("on", "true", "1", "yes"))
            elif action == "bt":
                device_ctrl.setBluetooth(val.lower() in ("on", "true", "1", "yes"))
            elif action == "brightness":
                lvl, err = _parse_int(val, 10, 100, "brightness")
                if err:
                    return {"ok": False, "error": err}
                device_ctrl.setBrightness(lvl)
            elif action == "power":
                device_ctrl.setPowerProfile(val)
            elif action == "mission":
                device_ctrl.activateMission(val)
            elif action == "refresh":
                device_ctrl.refresh()
            else:
                return {"ok": False, "error": f"Acción device inválida: {action}"}
            return {"ok": True}
        if cmd == "voice":
            action = str(payload.get("action", "status")).lower()
            if action == "status":
                return {"ok": True, **voice_ctrl.status_dict()}
            if action == "on":
                voice_ctrl.setEnabled(True)
                return {"ok": True, "enabled": True}
            if action == "off":
                voice_ctrl.setEnabled(False)
                return {"ok": True, "enabled": False}
            if action == "trigger":
                voice_ctrl.triggerNow()
                return {"ok": True, "triggered": True}
            if action == "chime":
                voice_ctrl.testChime()
                return {"ok": True}
            if action == "stop-speaking":
                voice_ctrl.stopSpeaking()
                return {"ok": True}
            if action == "storage":
                voice_ctrl.refreshStorageStats()
                return {"ok": True, "storage": voice_ctrl.storageStats}
            if action == "clear-cache":
                voice_ctrl.clearTtsCacheAction()
                return {"ok": True, "storage": voice_ctrl.storageStats}
            if action == "clear-whisper":
                voice_ctrl.clearUnusedWhisperModelsAction()
                return {"ok": True, "storage": voice_ctrl.storageStats}
            if action == "say":
                text = str(payload.get("text", "")).strip()
                if not text:
                    return {"ok": False, "error": "Texto vacío"}
                voice_ctrl.simulateCommand(text)
                return {"ok": True, "text": text, "lastReply": voice_ctrl.lastReply}
            return {"ok": False, "error": f"Acción voice inválida: {action}"}
        if cmd == "kde":
            action = str(payload.get("action", "status")).lower()
            if action == "status":
                return {"ok": True, **kde_ctrl.status_dict()}
            if action == "refresh":
                kde_ctrl.refresh(); return {"ok": True}
            if action == "desktop-next":
                kde_ctrl.nextDesktop(); return {"ok": True}
            if action == "desktop-prev":
                kde_ctrl.prevDesktop(); return {"ok": True}
            if action == "show-desktop":
                kde_ctrl.toggleShowDesktop(); return {"ok": True}
            if action == "capture":
                mode = str(payload.get("mode", "region"))
                kde_ctrl.captureScreenshot(mode, bool(payload.get("analyze", False)))
                return {"ok": True}
            return {"ok": False, "error": f"Acción kde inválida: {action}"}
        if cmd == "palette" and win:
            win.setProperty("paletteOpen", not bool(win.property("paletteOpen")))
            return {"ok": True, "paletteOpen": bool(win.property("paletteOpen"))}
        if cmd == "app":
            action = str(payload.get("action", "launch")).lower()
            target = str(payload.get("target", "")).strip()
            if action == "list":
                return {"ok": True, "apps": [a["id"] for a in app_launcher.apps], "systemCount": app_launcher.systemAppsCount}
            if action == "syslist":
                return {"ok": True, "count": app_launcher.systemAppsCount, "categories": app_launcher.systemCategories}
            if action == "launch" and target:
                ok = app_launcher.launchBinaryOrApp(target)
                return {"ok": ok, "target": target}
            return {"ok": False, "error": f"Acción app inválida: {action}"}

        return {"ok": False, "error": f"Comando desconocido: {cmd}"}

    def handle_new_connection() -> None:
        conn = server.nextPendingConnection()
        if conn is None:
            return
        buf = b""
        deadline = time.monotonic() + 1.5
        while time.monotonic() < deadline and len(buf) < MAX_IPC_BYTES:
            if conn.bytesAvailable() > 0 or conn.waitForReadyRead(200):
                buf += bytes(conn.readAll())
                if b"\n" in buf:
                    break
            elif conn.state() != QLocalSocket.LocalSocketState.ConnectedState:
                break
        if buf:
            raw = buf.decode("utf-8", errors="ignore")
            resp = dispatch_ipc(raw)
            conn.write((json.dumps(resp, ensure_ascii=False) + "\n").encode("utf-8"))
            conn.flush()
            if conn.state() == QLocalSocket.LocalSocketState.ConnectedState and conn.bytesToWrite() > 0:
                conn.waitForBytesWritten(400)
        conn.disconnectFromServer()

    server.newConnection.connect(handle_new_connection)
    ret = app.exec()
    host.teardown()
    del engine
    return ret


if __name__ == "__main__":
    raise SystemExit(main())
