"""Configurable desktop app launcher and safe PC quick actions."""

from __future__ import annotations

import json
import os
import shutil
import subprocess
from pathlib import Path

from PyQt6.QtCore import QObject, pyqtProperty, pyqtSignal, pyqtSlot


class AppLauncher(QObject):
    """Loads favorite apps from config/apps.json and executes safe system actions."""

    appsChanged = pyqtSignal()
    notice = pyqtSignal(str, str)

    def __init__(self, config_path: Path, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._config_path = config_path
        self._apps: list[dict] = []
        self.reload()

    @pyqtProperty("QVariantList", notify=appsChanged)
    def apps(self) -> list[dict]:
        return self._apps

    @pyqtSlot()
    def reload(self) -> None:
        try:
            raw = json.loads(self._config_path.read_text(encoding="utf-8"))
            entries = raw.get("apps", [])
        except Exception as exc:
            self._apps = []
            self.notice.emit("error", f"No se pudo leer apps.json: {exc}")
            self.appsChanged.emit()
            return

        hydrated: list[dict] = []
        for entry in entries:
            cmd = entry.get("command") or []
            available = False
            if isinstance(cmd, list) and cmd:
                exe = str(cmd[0])
                available = os.path.isfile(exe) and os.access(exe, os.X_OK) or shutil.which(exe) is not None
            hydrated.append({
                "id": str(entry.get("id", "")),
                "name": str(entry.get("name", "App")),
                "subtitle": str(entry.get("subtitle", "")),
                "category": str(entry.get("category", "APP")),
                "badge": str(entry.get("badge", "•"))[:3],
                "accent": str(entry.get("accent", "#22D3EE")),
                "command": list(cmd),
                "available": available,
            })

        self._apps = hydrated
        self.appsChanged.emit()

    @pyqtSlot(str)
    def launchApp(self, app_id: str) -> None:
        target = next((a for a in self._apps if a["id"] == app_id), None)
        if target is None:
            self.notice.emit("warn", f"Aplicación desconocida: {app_id}")
            return
        cmd = target["command"]
        if not cmd or not target["available"]:
            self.notice.emit("warn", f"{target['name']} no está disponible en este equipo")
            return
        try:
            spawn_cmd = ["systemd-run", "--user", "--collect", "--quiet", "--", *cmd] if shutil.which("systemd-run") else cmd
            subprocess.Popen(
                spawn_cmd,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            self.notice.emit("ok", f"Lanzando {target['name']}")
        except Exception as exc:
            self.notice.emit("error", f"Error abriendo {target['name']}: {exc}")

    @pyqtSlot(str, result=bool)
    def launchBinaryOrApp(self, target: str) -> bool:
        """Launches a configured app ID or system GUI binary detached via systemd-run."""
        name = (target or "").strip()
        if not name:
            return False
        if any(a["id"] == name for a in self._apps):
            self.launchApp(name)
            return True
        resolved = name if (os.path.isfile(name) and os.access(name, os.X_OK)) else shutil.which(name)
        if not resolved:
            self.notice.emit("warn", f"Aplicación no encontrada: {name}")
            return False
        try:
            spawn_cmd = ["systemd-run", "--user", "--collect", "--quiet", "--", resolved] if shutil.which("systemd-run") else [resolved]
            subprocess.Popen(
                spawn_cmd,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            self.notice.emit("ok", f"Lanzando {Path(resolved).name}")
            return True
        except Exception as exc:
            self.notice.emit("error", f"Error abriendo {name}: {exc}")
            return False

    @pyqtSlot(str)
    def systemAction(self, action_id: str) -> None:
        actions: dict[str, tuple[str, list[str]]] = {
            "lock": ("Bloqueando pantalla", ["loginctl", "lock-session"]),
            "files": ("Abriendo Proyectos", ["dolphin", str(Path.home() / "Datos" / "Datos Juan" / "ProyectosSoftware")]),
            "terminal": ("Abriendo Konsole", ["konsole", "--workdir", str(Path.home() / "Datos" / "Datos Juan" / "ProyectosSoftware")]),
            "screenshot": ("Abriendo Spectacle", ["spectacle"]),
            "edit_apps": ("Editando apps.json", ["kate", str(self._config_path)]),
            "sys_monitor": ("Abriendo Monitor KDE", ["plasma-systemmonitor"]),
        }
        if action_id not in actions:
            self.notice.emit("warn", f"Acción desconocida: {action_id}")
            return
        label, cmd = actions[action_id]
        if shutil.which(cmd[0]) is None and action_id == "edit_apps":
            cmd = ["kwrite", str(self._config_path)] if shutil.which("kwrite") else ["xdg-open", str(self._config_path)]
        try:
            subprocess.Popen(
                cmd,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            self.notice.emit("ok", label)
        except Exception as exc:
            self.notice.emit("error", f"{label}: {exc}")

    @pyqtSlot(str)
    def copyText(self, text: str) -> None:
        if not text:
            return
        if shutil.which("wl-copy"):
            try:
                subprocess.run(["wl-copy"], input=text, text=True, timeout=1.5, check=False)
                self.notice.emit("ok", "Copiado al portapapeles")
            except Exception as exc:
                self.notice.emit("error", f"Error copiando: {exc}")
