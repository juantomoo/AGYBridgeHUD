"""Native Linux / KDE Plasma device controller (zero external project dependencies)."""

from __future__ import annotations

import json
import re
import shutil
import subprocess
import threading
import time
from pathlib import Path

from PyQt6.QtCore import QObject, QTimer, pyqtProperty, pyqtSignal, pyqtSlot

from backend.debug_bus import DebugBus


_PD_SERVICE = "org.kde.Solid.PowerManagement"
_BR_PATH = "/org/kde/Solid/PowerManagement/Actions/BrightnessControl"
_BR_IFACE = "org.kde.Solid.PowerManagement.Actions.BrightnessControl"
_PP_PATH = "/org/kde/Solid/PowerManagement/Actions/PowerProfile"
_PP_IFACE = "org.kde.Solid.PowerManagement.Actions.PowerProfile"


class DeviceControl(QObject):
    """Controls Wi-Fi, Bluetooth, screen brightness, power profile, clipboard, and mission modes."""

    stateChanged = pyqtSignal()
    missionsChanged = pyqtSignal()
    alertsChanged = pyqtSignal()
    notice = pyqtSignal(str, str)

    def __init__(
        self,
        missions_path: Path,
        media_ctrl,
        app_launcher,
        sys_mon,
        debug_bus: DebugBus,
        parent: QObject | None = None,
    ) -> None:
        super().__init__(parent)
        self._missions_path = missions_path
        self._media = media_ctrl
        self._launcher = app_launcher
        self._sys_mon = sys_mon
        self._debug = debug_bus

        self._lock = threading.Lock()
        self._wifi_enabled: bool = False
        self._wifi_ssid: str = "Desconectado"
        self._bt_enabled: bool = False
        self._bt_available: bool = False
        self._brightness_percent: int = 100
        self._brightness_max: int = 10000
        self._brightness_available: bool = False
        self._power_profile: str = "balanced"
        self._power_choices: list[str] = ["power-saver", "balanced", "performance"]
        self._active_mission: str = "normal"
        self._missions: list[dict] = []
        self._automations: dict = {
            "lowBatteryAutoEco": False,
            "lowBatteryThreshold": 20,
        }
        self._auto_eco_triggered: bool = False
        self._autostart_path: Path = Path.home() / ".config" / "autostart" / "agy-bridge-hud.desktop"
        self._alerts: list[dict] = []
        self._last_alert_notify: dict[str, float] = {}
        self._clipboard_preview: str = ""
        self._pending_brightness: int | None = None

        self._br_debounce = QTimer(self)
        self._br_debounce.setSingleShot(True)
        self._br_debounce.setInterval(150)
        self._br_debounce.timeout.connect(self._flush_brightness)

        self.reloadMissions()
        self.refresh()

        self._timer = QTimer(self)
        self._timer.setInterval(8000)
        self._timer.timeout.connect(self.refresh)
        self._timer.start()

        self._sys_mon.statsChanged.connect(self._evaluate_alerts)
        QTimer.singleShot(2500, self._evaluate_alerts)

    @pyqtSlot(bool)
    def setVisible(self, visible: bool) -> None:
        self._timer.setInterval(8000 if visible else 30000)

    # ---------- Properties ----------
    @pyqtProperty(bool, notify=stateChanged)
    def wifiEnabled(self) -> bool:
        return self._wifi_enabled

    @pyqtProperty(str, notify=stateChanged)
    def wifiSsid(self) -> str:
        return self._wifi_ssid

    @pyqtProperty(bool, notify=stateChanged)
    def btEnabled(self) -> bool:
        return self._bt_enabled

    @pyqtProperty(bool, notify=stateChanged)
    def btAvailable(self) -> bool:
        return self._bt_available

    @pyqtProperty(int, notify=stateChanged)
    def brightnessPercent(self) -> int:
        return self._brightness_percent

    @pyqtProperty(bool, notify=stateChanged)
    def brightnessAvailable(self) -> bool:
        return self._brightness_available

    @pyqtProperty(str, notify=stateChanged)
    def powerProfile(self) -> str:
        return self._power_profile

    @pyqtProperty("QVariantList", notify=stateChanged)
    def powerChoices(self) -> list[str]:
        return self._power_choices

    @pyqtProperty(str, notify=missionsChanged)
    def activeMission(self) -> str:
        return self._active_mission

    @pyqtProperty("QVariantList", notify=missionsChanged)
    def missions(self) -> list[dict]:
        return self._missions

    @pyqtProperty(bool, notify=missionsChanged)
    def lowBatteryAutoEco(self) -> bool:
        return bool(self._automations.get("lowBatteryAutoEco", False))

    @pyqtProperty(int, notify=missionsChanged)
    def lowBatteryThreshold(self) -> int:
        return int(self._automations.get("lowBatteryThreshold", 20))

    @pyqtProperty(bool, notify=stateChanged)
    def autostartEnabled(self) -> bool:
        return self._autostart_path.is_file()

    @pyqtProperty("QVariantList", notify=alertsChanged)
    def alerts(self) -> list[dict]:
        return self._alerts

    @pyqtProperty(str, notify=stateChanged)
    def clipboardPreview(self) -> str:
        return self._clipboard_preview

    # ---------- Helpers ----------
    @staticmethod
    def _run(cmd: list[str], timeout: float = 3.0) -> tuple[int, str, str]:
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
    def _split_nmcli_line(line: str) -> list[str]:
        """Splits an `nmcli -t` line respecting backslash-escaped colons."""
        parts: list[str] = []
        buf: list[str] = []
        esc = False
        for ch in line:
            if esc:
                buf.append(ch)
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == ":":
                parts.append("".join(buf))
                buf = []
            else:
                buf.append(ch)
        parts.append("".join(buf))
        return parts

    def _run_bg(self, fn) -> None:
        threading.Thread(target=fn, daemon=True).start()

    # ---------- Polling ----------
    @pyqtSlot()
    def refresh(self) -> None:
        def worker() -> None:
            wifi_on = self._wifi_enabled
            wifi_ssid = self._wifi_ssid
            bt_avail = self._bt_available
            bt_on = self._bt_enabled
            br_max = self._brightness_max
            br_pct = self._brightness_percent
            br_avail = self._brightness_available
            power = self._power_profile
            choices = self._power_choices

            # Wi-Fi via nmcli
            if shutil.which("nmcli"):
                rc, out, _ = self._run(["nmcli", "radio", "wifi"])
                if rc == 0:
                    wifi_on = out.lower() == "enabled"
                rc, active, _ = self._run(["nmcli", "-t", "-f", "NAME,TYPE,STATE", "connection", "show", "--active"])
                ssid = "Desconectado"
                if rc == 0 and active:
                    for line in active.splitlines():
                        parts = self._split_nmcli_line(line)
                        if len(parts) >= 3 and "wireless" in parts[1] and parts[2] == "activated":
                            ssid = parts[0]
                            break
                wifi_ssid = ssid if wifi_on else "Wi-Fi apagado"

            # Bluetooth via bluetoothctl
            if shutil.which("bluetoothctl"):
                rc, out, _ = self._run(["bluetoothctl", "show"], timeout=2.5)
                if rc == 0 and out:
                    bt_avail = True
                    bt_on = "Powered: yes" in out
                else:
                    bt_avail = False

            # KDE PowerDevil brightness & power profile via qdbus-qt6
            if shutil.which("qdbus-qt6"):
                rc_max, out_max, _ = self._run(["qdbus-qt6", _PD_SERVICE, _BR_PATH, f"{_BR_IFACE}.brightnessMax"])
                rc_cur, out_cur, _ = self._run(["qdbus-qt6", _PD_SERVICE, _BR_PATH, f"{_BR_IFACE}.brightness"])
                if rc_max == 0 and rc_cur == 0:
                    try:
                        bmax = max(1, int(out_max))
                        bcur = max(0, int(out_cur))
                        br_max = bmax
                        br_pct = max(0, min(100, int(round(bcur * 100.0 / bmax))))
                        br_avail = True
                    except ValueError:
                        br_avail = False

                rc_pp, out_pp, _ = self._run(["qdbus-qt6", _PD_SERVICE, _PP_PATH, f"{_PP_IFACE}.currentProfile"])
                if rc_pp == 0 and out_pp:
                    power = out_pp
                rc_ch, out_ch, _ = self._run(["qdbus-qt6", _PD_SERVICE, _PP_PATH, f"{_PP_IFACE}.profileChoices"])
                if rc_ch == 0 and out_ch:
                    parsed = [c.strip() for c in out_ch.splitlines() if c.strip()]
                    if parsed:
                        choices = parsed

            with self._lock:
                changed = (
                    wifi_on != self._wifi_enabled
                    or wifi_ssid != self._wifi_ssid
                    or bt_avail != self._bt_available
                    or bt_on != self._bt_enabled
                    or br_pct != self._brightness_percent
                    or br_avail != self._brightness_available
                    or power != self._power_profile
                    or choices != self._power_choices
                )
                self._wifi_enabled = wifi_on
                self._wifi_ssid = wifi_ssid
                self._bt_available = bt_avail
                self._bt_enabled = bt_on
                self._brightness_max = br_max
                self._brightness_percent = br_pct
                self._brightness_available = br_avail
                self._power_profile = power
                self._power_choices = choices

            if changed:
                try:
                    self.stateChanged.emit()
                except RuntimeError:
                    pass

        self._run_bg(worker)

    # ---------- Device Controls ----------
    @pyqtSlot(bool)
    def setWifi(self, enabled: bool) -> None:
        state = "on" if enabled else "off"

        def worker() -> None:
            rc, _, err = self._run(["nmcli", "radio", "wifi", state], timeout=5.0)
            if rc == 0:
                self._debug.log("OK", "DEV", f"Wi-Fi -> {state}")
                self.notice.emit("ok", f"Wi-Fi {'activado' if enabled else 'apagado'}")
            else:
                self._debug.log("ERROR", "DEV", f"Wi-Fi {state} falló: {err}")
                self.notice.emit("error", f"Wi-Fi: {err or 'error'}")
            self.refresh()

        self._run_bg(worker)

    @pyqtSlot(bool)
    def setBluetooth(self, enabled: bool) -> None:
        state = "on" if enabled else "off"

        def worker() -> None:
            rc, _, err = self._run(["bluetoothctl", "power", state], timeout=5.0)
            if rc == 0:
                self._debug.log("OK", "DEV", f"Bluetooth -> {state}")
                self.notice.emit("ok", f"Bluetooth {'activado' if enabled else 'apagado'}")
            else:
                self._debug.log("ERROR", "DEV", f"Bluetooth {state} falló: {err}")
                self.notice.emit("error", f"Bluetooth: {err or 'error'}")
            self.refresh()

        self._run_bg(worker)

    @pyqtSlot(int)
    def setBrightness(self, percent: int, from_mission: bool = False) -> None:
        clamped = max(10, min(100, int(percent)))
        with self._lock:
            self._brightness_percent = clamped
            self._pending_brightness = clamped
        if not from_mission and self._active_mission != "custom":
            self._active_mission = "custom"
            self.missionsChanged.emit()
        self.stateChanged.emit()
        if from_mission:
            self._flush_brightness()
        else:
            self._br_debounce.start()

    def _flush_brightness(self) -> None:
        with self._lock:
            if self._pending_brightness is None:
                return
            clamped = self._pending_brightness
            self._pending_brightness = None
            target = int(round(self._brightness_max * clamped / 100.0))

        def worker() -> None:
            rc, _, err = self._run(
                ["qdbus-qt6", _PD_SERVICE, _BR_PATH, f"{_BR_IFACE}.setBrightnessSilent", str(target)],
                timeout=3.0,
            )
            if rc == 0:
                self._debug.log("OK", "DEV", f"Brillo -> {clamped}%")
            else:
                self._debug.log("ERROR", "DEV", f"Brillo falló: {err}")
                self.notice.emit("error", f"Brillo: {err or 'error'}")

        self._run_bg(worker)

    @pyqtSlot(str)
    def setPowerProfile(self, profile: str, from_mission: bool = False) -> None:
        if profile not in self._power_choices:
            self.notice.emit("warn", f"Perfil no válido: {profile}")
            return
        if not from_mission and self._active_mission != "custom":
            self._active_mission = "custom"
            self.missionsChanged.emit()

        def worker() -> None:
            rc, _, err = self._run(
                ["qdbus-qt6", _PD_SERVICE, _PP_PATH, f"{_PP_IFACE}.setProfile", profile],
                timeout=3.0,
            )
            if rc == 0:
                with self._lock:
                    self._power_profile = profile
                self._debug.log("OK", "DEV", f"Energía -> {profile}")
                self.notice.emit("ok", f"Perfil energía: {profile}")
                try:
                    self.stateChanged.emit()
                except RuntimeError:
                    pass
            else:
                self._debug.log("ERROR", "DEV", f"Energía falló: {err}")
                self.notice.emit("error", f"Energía: {err or 'error'}")

        self._run_bg(worker)

    @pyqtSlot(result=str)
    def readClipboard(self) -> str:
        if not shutil.which("wl-paste"):
            return ""
        rc, out, err = self._run(["wl-paste", "--no-newline"], timeout=1.5)
        if rc != 0:
            self._debug.log("WARN", "CLIP", f"No se pudo leer portapapeles: {err}")
            return ""
        self._clipboard_preview = out[:140].replace("\n", " ")
        self.stateChanged.emit()
        self._debug.log("INFO", "CLIP", f"Portapapeles leído ({len(out)} chars)")
        return out

    @pyqtSlot(str, str)
    def notify(self, title: str, body: str) -> None:
        if shutil.which("notify-send"):
            self._run(["notify-send", "-a", "AGY Bridge HUD", title, body], timeout=2.0)

    # ---------- Mission Modes & Automations ----------
    def _write_missions_file(self) -> bool:
        try:
            self._missions_path.parent.mkdir(parents=True, exist_ok=True)
            payload = {"missions": self._missions, "automations": self._automations}
            self._missions_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
            return True
        except OSError as exc:
            self._debug.log("ERROR", "MISSION", f"Error guardando missions.json: {exc}")
            self.notice.emit("error", f"No se pudo guardar missions.json: {exc}")
            return False

    @pyqtSlot()
    def reloadMissions(self) -> None:
        try:
            raw = json.loads(self._missions_path.read_text(encoding="utf-8"))
            self._missions = list(raw.get("missions", []))
            if isinstance(raw.get("automations"), dict):
                self._automations.update(raw["automations"])
        except Exception as exc:
            self._missions = []
            self._debug.log("ERROR", "MISSION", f"Error leyendo missions.json: {exc}")
        self.missionsChanged.emit()

    @pyqtSlot("QVariantMap", result=bool)
    def saveMission(self, mission_data: dict) -> bool:
        """Creates or updates a mission mode in config/missions.json."""
        name = str(mission_data.get("name", "")).strip()
        if not name:
            self.notice.emit("warn", "El nombre de la misión es obligatorio")
            return False
        raw_id = str(mission_data.get("id", "")).strip().lower()
        mid = re.sub(r"[^a-z0-9_-]+", "_", raw_id or name.lower()).strip("_") or "mision"
        entry: dict = {
            "id": mid,
            "name": name[:28],
            "subtitle": str(mission_data.get("subtitle", "")).strip()[:40],
            "accent": str(mission_data.get("accent", "#64B496")).strip() or "#64B496",
        }
        pp = str(mission_data.get("powerProfile", "")).strip()
        if pp in ("power-saver", "balanced", "performance"):
            entry["powerProfile"] = pp
        br = mission_data.get("brightness")
        if br is not None and str(br).strip() != "":
            try:
                entry["brightness"] = max(10, min(100, int(br)))
            except (TypeError, ValueError):
                pass
        vol = mission_data.get("volume")
        if vol is not None and str(vol).strip() != "":
            try:
                entry["volume"] = max(0, min(100, int(vol)))
            except (TypeError, ValueError):
                pass
        if mission_data.get("pauseMedia"):
            entry["pauseMedia"] = True
        if "muteSpeaker" in mission_data and mission_data["muteSpeaker"] is not None:
            entry["muteSpeaker"] = bool(mission_data["muteSpeaker"])
        if "muteMic" in mission_data and mission_data["muteMic"] is not None:
            entry["muteMic"] = bool(mission_data["muteMic"])
        apps_raw = mission_data.get("launchApps", [])
        if isinstance(apps_raw, str):
            apps_list = [a.strip() for a in apps_raw.split(",") if a.strip()]
        else:
            apps_list = [str(a).strip() for a in (apps_raw or []) if str(a).strip()]
        if apps_list:
            entry["launchApps"] = apps_list

        idx = next((i for i, m in enumerate(self._missions) if m.get("id") == mid), -1)
        if idx >= 0:
            self._missions[idx] = entry
            msg = f"Misión actualizada: {entry['name']}"
        else:
            self._missions.append(entry)
            msg = f"Misión creada: {entry['name']}"
        ok = self._write_missions_file()
        if ok:
            self.missionsChanged.emit()
            self._debug.log("OK", "MISSION", msg)
            self.notice.emit("ok", msg)
        return ok

    @pyqtSlot(str, result=bool)
    def deleteMission(self, mission_id: str) -> bool:
        mid = (mission_id or "").strip()
        if not mid:
            return False
        before = len(self._missions)
        self._missions = [m for m in self._missions if m.get("id") != mid]
        if len(self._missions) == before:
            return False
        if self._active_mission == mid:
            self._active_mission = self._missions[0]["id"] if self._missions else "custom"
        ok = self._write_missions_file()
        if ok:
            self.missionsChanged.emit()
            self.notice.emit("ok", f"Misión eliminada: {mid}")
        return ok

    @pyqtSlot(bool, int)
    def setLowBatteryAutomation(self, enabled: bool, threshold: int) -> None:
        self._automations["lowBatteryAutoEco"] = bool(enabled)
        self._automations["lowBatteryThreshold"] = max(5, min(50, int(threshold)))
        self._auto_eco_triggered = False
        if self._write_missions_file():
            self.missionsChanged.emit()
            self.notice.emit("ok", f"Auto-ECO batería baja: {'ON' if enabled else 'OFF'} (≤ {self._automations['lowBatteryThreshold']}%)")

    @pyqtSlot(bool)
    def setAutostartEnabled(self, enabled: bool) -> None:
        try:
            if enabled:
                project_dir = self._missions_path.resolve().parent.parent
                run_sh = project_dir / "run.sh"
                self._autostart_path.parent.mkdir(parents=True, exist_ok=True)
                content = (
                    "[Desktop Entry]\n"
                    "Name=AGY Bridge HUD\n"
                    "GenericName=Puente de Mando IA\n"
                    f"Exec=\"{run_sh}\"\n"
                    "Icon=utilities-system-monitor\n"
                    "Terminal=false\n"
                    "Type=Application\n"
                    "X-KDE-AutostartPhase=2\n"
                )
                self._autostart_path.write_text(content, encoding="utf-8")
                self.notice.emit("ok", "Inicio automático KDE activado")
            else:
                if self._autostart_path.exists():
                    self._autostart_path.unlink()
                self.notice.emit("ok", "Inicio automático KDE desactivado")
            self.stateChanged.emit()
        except OSError as exc:
            self.notice.emit("error", f"Autostart: {exc}")

    @pyqtSlot(str)
    def activateMission(self, mission_id: str) -> None:
        mission = next((m for m in self._missions if m.get("id") == mission_id), None)
        if mission is None:
            self.notice.emit("warn", f"Misión desconocida: {mission_id}")
            return
        self._active_mission = mission_id
        self.missionsChanged.emit()
        self._debug.log("INFO", "MISSION", f"Activando modo: {mission.get('name', mission_id)}")

        if "powerProfile" in mission:
            self.setPowerProfile(str(mission["powerProfile"]), from_mission=True)
        if "brightness" in mission and self._brightness_available:
            self.setBrightness(int(mission["brightness"]), from_mission=True)
        if "volume" in mission:
            self._media.setVolume(int(mission["volume"]))
        if "muteSpeaker" in mission:
            if bool(mission["muteSpeaker"]) != self._media.muted:
                self._media.toggleMute()
        if "muteMic" in mission:
            if bool(mission["muteMic"]) != self._media.micMuted:
                self._media.toggleMicMute()
        if mission.get("pauseMedia") and self._media.status == "Playing":
            self._media.playPause()
        for app_id in mission.get("launchApps", []):
            self._launcher.launchApp(str(app_id))

        self.notice.emit("ok", f"Modo activo: {mission.get('name', mission_id)}")
        self.notify("AGY Bridge HUD", f"Modo activado: {mission.get('name', mission_id)}")

    # ---------- Proactive Alerts ----------
    def _evaluate_alerts(self) -> None:
        found: list[dict] = []
        if self._sys_mon.diskPercent >= 90:
            found.append({
                "id": "disk_high",
                "level": "warn",
                "text": f"Disco raíz al {int(self._sys_mon.diskPercent)}% ({self._sys_mon.diskUsedGb:.0f}/{self._sys_mon.diskTotalGb:.0f}G)",
            })
        if self._sys_mon.cpuTemp >= 82:
            found.append({
                "id": "cpu_hot",
                "level": "error",
                "text": f"CPU caliente: {self._sys_mon.cpuTemp:.0f}°C",
            })
        if 0 <= self._sys_mon.batteryPercent <= 20 and not self._sys_mon.batteryPlugged:
            found.append({
                "id": "batt_low",
                "level": "warn",
                "text": f"Batería baja: {int(self._sys_mon.batteryPercent)}%",
            })

        # Optional battery-low -> ECO automation
        bp = self._sys_mon.batteryPercent
        if bp >= 0:
            thr = int(self._automations.get("lowBatteryThreshold", 20))
            if self._sys_mon.batteryPlugged or bp > thr + 5:
                self._auto_eco_triggered = False
            elif (
                self._automations.get("lowBatteryAutoEco", False)
                and not self._auto_eco_triggered
                and bp <= thr
                and self._power_profile != "power-saver"
            ):
                self._auto_eco_triggered = True
                self.setPowerProfile("power-saver", from_mission=True)
                self._debug.log("INFO", "AUTO", f"Batería {int(bp)}% ≤ {thr}% -> perfil ECO automático")
                self.notify("AGY Bridge HUD", f"Batería {int(bp)}% — perfil ECO activado automáticamente")

        now = time.monotonic()
        for alert in found:
            aid = alert["id"]
            if now - self._last_alert_notify.get(aid, 0.0) > 900.0:
                self._last_alert_notify[aid] = now
                self._debug.log(alert["level"].upper(), "ALERT", alert["text"])
                self.notify("Alerta de Sistema", alert["text"])

        if found != self._alerts:
            self._alerts = found
            self.alertsChanged.emit()

    def status_dict(self) -> dict:
        return {
            "wifiEnabled": self._wifi_enabled,
            "wifiSsid": self._wifi_ssid,
            "btEnabled": self._bt_enabled,
            "btAvailable": self._bt_available,
            "brightnessPercent": self._brightness_percent,
            "brightnessAvailable": self._brightness_available,
            "powerProfile": self._power_profile,
            "powerChoices": self._power_choices,
            "activeMission": self._active_mission,
            "alerts": self._alerts,
        }
