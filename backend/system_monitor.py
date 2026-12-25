"""Real-time PC telemetry controller backed by psutil."""

from __future__ import annotations

import os
import time
from collections import deque

import psutil
from PyQt6.QtCore import QObject, QTimer, pyqtProperty, pyqtSignal, pyqtSlot


_CRITICAL_PROC_NAMES = {
    "systemd", "kwin_wayland", "kwin_x11", "plasmashell", "dbus-daemon",
    "dbus-broker", "sddm", "pipewire", "wireplumber", "NetworkManager",
    "powerdevil", "polkitd", "xdg-desktop-portal", "logind",
}


class SystemMonitor(QObject):
    """Polls CPU, RAM, swap, disk, network, sensors, battery, and processes."""

    statsChanged = pyqtSignal()
    processesChanged = pyqtSignal()
    notice = pyqtSignal(str, str)  # (level, message)

    HISTORY_LEN = 48

    def __init__(self, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._cpu_percent: float = 0.0
        self._cpu_cores: list[float] = []
        self._ram_percent: float = 0.0
        self._ram_used_gb: float = 0.0
        self._ram_total_gb: float = 0.0
        self._swap_percent: float = 0.0
        self._disk_percent: float = 0.0
        self._disk_used_gb: float = 0.0
        self._disk_total_gb: float = 0.0
        self._net_up_kbps: float = 0.0
        self._net_down_kbps: float = 0.0
        self._cpu_temp: float = -1.0
        self._gpu_temp: float = -1.0
        self._nvme_temp: float = -1.0
        self._battery_percent: float = -1.0
        self._battery_plugged: bool = False
        self._uptime_text: str = "--"
        self._load_avg: str = "--"
        self._hostname: str = os.uname().nodename
        self._cpu_count: int = psutil.cpu_count(logical=True) or 1

        self._cpu_history: deque[float] = deque([0.0] * self.HISTORY_LEN, maxlen=self.HISTORY_LEN)
        self._ram_history: deque[float] = deque([0.0] * self.HISTORY_LEN, maxlen=self.HISTORY_LEN)
        self._net_history: deque[float] = deque([0.0] * self.HISTORY_LEN, maxlen=self.HISTORY_LEN)

        self._top_processes: list[dict] = []
        self._last_net = psutil.net_io_counters()
        self._last_net_ts = time.monotonic()

        # Prime psutil CPU counters so the first tick is accurate.
        psutil.cpu_percent(interval=None, percpu=True)

        self._window_visible: bool = True
        self._system_tab_active: bool = False

        self._timer = QTimer(self)
        self._timer.setInterval(1500)
        self._timer.timeout.connect(self.refresh)
        self._timer.start()

        self._proc_tick = 0
        self.refresh()
        # Capture an initial CPU delta once the UI finishes booting.
        QTimer.singleShot(900, self.refresh)

    @pyqtSlot(bool, bool)
    def setActivity(self, visible: bool, system_tab_active: bool) -> None:
        self._window_visible = bool(visible)
        was_sys = self._system_tab_active
        self._system_tab_active = bool(system_tab_active)
        self._timer.setInterval(1500 if self._window_visible else 3000)
        if self._window_visible and self._system_tab_active and not was_sys:
            self.refreshProcesses()

    @pyqtProperty(float, notify=statsChanged)
    def cpuPercent(self) -> float:
        return self._cpu_percent

    @pyqtProperty("QVariantList", notify=statsChanged)
    def cpuCores(self) -> list[float]:
        return self._cpu_cores

    @pyqtProperty(float, notify=statsChanged)
    def ramPercent(self) -> float:
        return self._ram_percent

    @pyqtProperty(float, notify=statsChanged)
    def ramUsedGb(self) -> float:
        return self._ram_used_gb

    @pyqtProperty(float, notify=statsChanged)
    def ramTotalGb(self) -> float:
        return self._ram_total_gb

    @pyqtProperty(float, notify=statsChanged)
    def swapPercent(self) -> float:
        return self._swap_percent

    @pyqtProperty(float, notify=statsChanged)
    def diskPercent(self) -> float:
        return self._disk_percent

    @pyqtProperty(float, notify=statsChanged)
    def diskUsedGb(self) -> float:
        return self._disk_used_gb

    @pyqtProperty(float, notify=statsChanged)
    def diskTotalGb(self) -> float:
        return self._disk_total_gb

    @pyqtProperty(float, notify=statsChanged)
    def netUpKbps(self) -> float:
        return self._net_up_kbps

    @pyqtProperty(float, notify=statsChanged)
    def netDownKbps(self) -> float:
        return self._net_down_kbps

    @pyqtProperty(float, notify=statsChanged)
    def cpuTemp(self) -> float:
        return self._cpu_temp

    @pyqtProperty(float, notify=statsChanged)
    def gpuTemp(self) -> float:
        return self._gpu_temp

    @pyqtProperty(float, notify=statsChanged)
    def nvmeTemp(self) -> float:
        return self._nvme_temp

    @pyqtProperty(float, notify=statsChanged)
    def batteryPercent(self) -> float:
        return self._battery_percent

    @pyqtProperty(bool, notify=statsChanged)
    def batteryPlugged(self) -> bool:
        return self._battery_plugged

    @pyqtProperty(str, notify=statsChanged)
    def uptimeText(self) -> str:
        return self._uptime_text

    @pyqtProperty(str, notify=statsChanged)
    def loadAvg(self) -> str:
        return self._load_avg

    @pyqtProperty(str, constant=True)
    def hostname(self) -> str:
        return self._hostname

    @pyqtProperty(int, constant=True)
    def cpuCount(self) -> int:
        return self._cpu_count

    @pyqtProperty("QVariantList", notify=statsChanged)
    def cpuHistory(self) -> list[float]:
        return list(self._cpu_history)

    @pyqtProperty("QVariantList", notify=statsChanged)
    def ramHistory(self) -> list[float]:
        return list(self._ram_history)

    @pyqtProperty("QVariantList", notify=statsChanged)
    def netHistory(self) -> list[float]:
        return list(self._net_history)

    @pyqtProperty("QVariantList", notify=processesChanged)
    def topProcesses(self) -> list[dict]:
        return self._top_processes

    @staticmethod
    def _format_uptime(seconds: float) -> str:
        total = int(max(0, seconds))
        days, rem = divmod(total, 86400)
        hours, rem = divmod(rem, 3600)
        mins, _ = divmod(rem, 60)
        if days > 0:
            return f"{days}d {hours:02d}h {mins:02d}m"
        return f"{hours:02d}h {mins:02d}m"

    @pyqtSlot()
    def refresh(self) -> None:
        cores = psutil.cpu_percent(interval=None, percpu=True)
        if cores:
            self._cpu_cores = [round(c, 1) for c in cores]
            self._cpu_percent = round(sum(cores) / len(cores), 1)

        vm = psutil.virtual_memory()
        self._ram_percent = round(vm.percent, 1)
        self._ram_used_gb = round((vm.total - vm.available) / (1024 ** 3), 1)
        self._ram_total_gb = round(vm.total / (1024 ** 3), 1)

        try:
            sw = psutil.swap_memory()
            self._swap_percent = round(sw.percent, 1)
        except OSError:
            self._swap_percent = 0.0

        try:
            du = psutil.disk_usage("/")
            self._disk_percent = round(du.percent, 1)
            self._disk_used_gb = round(du.used / (1024 ** 3), 1)
            self._disk_total_gb = round(du.total / (1024 ** 3), 1)
        except OSError:
            pass

        now = time.monotonic()
        net = psutil.net_io_counters()
        dt = max(0.1, now - self._last_net_ts)
        self._net_up_kbps = round(max(0, net.bytes_sent - self._last_net.bytes_sent) / 1024.0 / dt, 1)
        self._net_down_kbps = round(max(0, net.bytes_recv - self._last_net.bytes_recv) / 1024.0 / dt, 1)
        self._last_net = net
        self._last_net_ts = now

        self._cpu_history.append(self._cpu_percent)
        self._ram_history.append(self._ram_percent)
        self._net_history.append(round(self._net_up_kbps + self._net_down_kbps, 1))

        # Temperatures via hwmon/psutil (no subprocess overhead).
        try:
            temps = psutil.sensors_temperatures() or {}
            self._cpu_temp = self._pick_temp(temps, ["k10temp", "coretemp", "zenpower", "acpitz"])
            self._gpu_temp = self._pick_temp(temps, ["amdgpu", "radeon", "nouveau"])
            self._nvme_temp = self._pick_temp(temps, ["nvme"])
        except Exception:
            pass

        try:
            batt = psutil.sensors_battery()
            if batt is not None:
                self._battery_percent = round(batt.percent, 0)
                self._battery_plugged = bool(batt.power_plugged)
            else:
                self._battery_percent = -1.0
        except Exception:
            self._battery_percent = -1.0

        self._uptime_text = self._format_uptime(time.time() - psutil.boot_time())
        try:
            l1, l5, l15 = os.getloadavg()
            self._load_avg = f"{l1:.2f} / {l5:.2f} / {l15:.2f}"
        except OSError:
            self._load_avg = "--"

        self.statsChanged.emit()

        # Only scan full process table when System tab is visible (cuts idle CPU sharply).
        if self._window_visible and self._system_tab_active:
            self._proc_tick += 1
            if self._proc_tick >= 3:
                self._proc_tick = 0
                self.refreshProcesses()

    @staticmethod
    def _pick_temp(temps: dict, keys: list[str]) -> float:
        for key in keys:
            entries = temps.get(key)
            if entries:
                val = entries[0].current
                if val is not None and val > 0:
                    return round(float(val), 1)
        return -1.0

    @pyqtSlot()
    def refreshProcesses(self) -> None:
        items: list[dict] = []
        for proc in psutil.process_iter(["pid", "name", "cpu_percent", "memory_info"]):
            try:
                info = proc.info
                mem = info.get("memory_info")
                mem_mb = round((mem.rss if mem else 0) / (1024 ** 2), 1)
                cpu = round(float(info.get("cpu_percent") or 0.0), 1)
                name = (info.get("name") or "?")[:28]
                pid = int(info["pid"])
                items.append({
                    "pid": pid,
                    "name": name,
                    "cpu": cpu,
                    "memMb": mem_mb,
                    "critical": pid <= 1000 or name in _CRITICAL_PROC_NAMES,
                })
            except (psutil.NoSuchProcess, psutil.AccessDenied, psutil.ZombieProcess):
                continue

        items.sort(key=lambda row: (row["memMb"], row["cpu"]), reverse=True)
        self._top_processes = items[:14]
        self.processesChanged.emit()

    @pyqtSlot(int, bool)
    def terminateProcess(self, pid: int, confirmed: bool = False) -> None:
        if pid <= 1 or pid == os.getpid():
            self.notice.emit("warn", f"Proceso protegido (PID {pid})")
            return
        try:
            proc = psutil.Process(pid)
            name = proc.name()
            if (pid <= 1000 or name in _CRITICAL_PROC_NAMES) and not confirmed:
                self.notice.emit("warn", f"Confirma antes de cerrar proceso crítico: {name} (PID {pid})")
                return
            proc.terminate()
            self.notice.emit("ok", f"Señal SIGTERM enviada a {name} (PID {pid})")
            QTimer.singleShot(800, self.refreshProcesses)
        except psutil.NoSuchProcess:
            self.notice.emit("warn", f"PID {pid} ya no existe")
            self.refreshProcesses()
        except psutil.AccessDenied:
            self.notice.emit("error", f"Permiso denegado para cerrar PID {pid}")
