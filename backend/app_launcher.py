"""Configurable favorite app launcher + full categorized freedesktop .desktop scanner."""

from __future__ import annotations

import configparser
import json
import os
import re
import shlex
import shutil
import subprocess
import unicodedata
from pathlib import Path

from PyQt6.QtCore import QObject, pyqtProperty, pyqtSignal, pyqtSlot


_DESKTOP_DIRS = [
    Path.home() / ".local" / "share" / "applications",
    Path.home() / ".local" / "share" / "flatpak" / "exports" / "share" / "applications",
    Path("/usr/local/share/applications"),
    Path("/var/lib/flatpak/exports/share/applications"),
    Path("/usr/share/applications"),
]

_FIELD_CODE_RE = re.compile(r"%[fFuUdDnNickvm]")

_CATEGORY_RULES: list[tuple[str, set[str]]] = [
    ("Desarrollo", {"Development", "IDE", "TextEditor", "Building", "Debugger", "RevisionControl", "WebDevelopment", "Programming"}),
    ("Gráficos", {"Graphics", "2DGraphics", "3DGraphics", "VectorGraphics", "RasterGraphics", "Photography", "Scanning", "Viewer"}),
    ("Internet", {"Network", "WebBrowser", "Email", "Chat", "InstantMessaging", "FileTransfer", "RemoteAccess", "News"}),
    ("Multimedia", {"AudioVideo", "Audio", "Video", "Player", "Music", "Recorder", "AudioVideoEditing", "Mixer", "TV"}),
    ("Oficina", {"Office", "WordProcessor", "Spreadsheet", "Presentation", "Publishing", "Calendar", "ContactManagement", "Finance", "Database"}),
    ("Ciencia", {"Science", "Education", "Geography", "Math", "Astronomy", "Biology", "Physics", "Chemistry", "Engineering", "GIS"}),
    ("Juegos", {"Game", "ActionGame", "AdventureGame", "ArcadeGame", "BoardGame", "Simulation", "StrategyGame", "RolePlaying"}),
    ("Sistema", {"System", "Settings", "HardwareSettings", "PackageManager", "TerminalEmulator", "Monitor", "FileManager", "Security", "Core"}),
    ("Utilidades", {"Utility", "Accessories", "Archiving", "Compression", "Calculator", "Clock", "Accessibility"}),
]

_DEFAULT_ICON_MAP = {
    "antigravity2": "antigravity2",
    "agy_tui": "utilities-terminal",
    "opencode": "applications-internet",
    "obsidian": "md.obsidian.Obsidian",
    "vscode": "code",
    "konsole": "utilities-terminal",
    "dolphin": "org.kde.dolphin",
    "artcraft": "ai.storyteller.artcraft-launcher",
    "qgis": "qgis",
    "chrome_eonaria": "google-chrome",
    "firefox": "firefox",
    "vlc": "vlc",
    "libreoffice": "libreoffice-startcenter",
}

_CATEGORY_ORDER = [
    "Todas", "Desarrollo", "Gráficos", "Internet", "Multimedia",
    "Oficina", "Ciencia", "Sistema", "Utilidades", "Juegos", "Otros",
]


def _fold(text: str) -> str:
    nfd = unicodedata.normalize("NFD", text or "")
    return "".join(ch for ch in nfd if unicodedata.category(ch) != "Mn").lower().strip()


def _map_category(raw_categories: str) -> str:
    tokens = {t.strip() for t in (raw_categories or "").split(";") if t.strip()}
    for label, match_set in _CATEGORY_RULES:
        if tokens & match_set:
            return label
    return "Otros"


def _strip_field_codes(exec_line: str) -> list[str]:
    if not exec_line:
        return []
    cleaned = _FIELD_CODE_RE.sub("", exec_line).replace("%%", "%").strip()
    try:
        parts = shlex.split(cleaned)
    except ValueError:
        parts = cleaned.split()
    # Drop orphaned flatpak @@u / @@ placeholders left after removing %U/%F.
    return [p for p in parts if p and p not in ("@@", "@@u")]


class AppLauncher(QObject):
    """Manages favorite apps (config/apps.json) and the full categorized system launcher."""

    appsChanged = pyqtSignal()
    systemAppsChanged = pyqtSignal()
    notice = pyqtSignal(str, str)

    def __init__(self, config_path: Path, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._config_path = config_path
        self._raw_favorites: list[dict] = []
        self._apps: list[dict] = []
        self._system_apps: list[dict] = []
        self._categories: list[str] = ["Todas"]
        self.reload()
        self.refreshSystemApps()

    @pyqtProperty("QVariantList", notify=appsChanged)
    def apps(self) -> list[dict]:
        return self._apps

    @pyqtProperty(int, notify=appsChanged)
    def favoriteCount(self) -> int:
        return len(self._apps)

    @pyqtProperty("QVariantList", notify=systemAppsChanged)
    def systemApps(self) -> list[dict]:
        return self._system_apps

    @pyqtProperty(int, notify=systemAppsChanged)
    def systemAppsCount(self) -> int:
        return len(self._system_apps)

    @pyqtProperty("QVariantList", notify=systemAppsChanged)
    def systemCategories(self) -> list[str]:
        return self._categories

    def _fav_keys(self) -> tuple[set[str], set[str], set[str]]:
        ids = {str(a.get("desktopId", "")).strip() for a in self._apps if a.get("desktopId")}
        names = {_fold(str(a.get("name", ""))) for a in self._apps if a.get("name")}
        cmds = {tuple(str(x) for x in (a.get("command") or [])) for a in self._apps if a.get("command")}
        return ids, names, cmds

    def _mark_favorites_on_system_apps(self) -> None:
        fav_ids, fav_names, fav_cmds = self._fav_keys()
        for app in self._system_apps:
            cmd_key = tuple(str(x) for x in (app.get("command") or []))
            app["isFavorite"] = (
                (app["desktopId"] in fav_ids)
                or (_fold(app["name"]) in fav_names)
                or (bool(cmd_key) and cmd_key in fav_cmds)
            )

    @pyqtSlot()
    def reload(self) -> None:
        try:
            raw = json.loads(self._config_path.read_text(encoding="utf-8"))
            entries = raw.get("apps", [])
        except Exception as exc:
            self._raw_favorites = []
            self._apps = []
            self.notice.emit("error", f"No se pudo leer apps.json: {exc}")
            self.appsChanged.emit()
            return

        self._raw_favorites = list(entries)
        hydrated: list[dict] = []
        for entry in entries:
            cmd = entry.get("command") or []
            available = False
            exe_name = ""
            if isinstance(cmd, list) and cmd:
                exe = str(cmd[0])
                exe_name = Path(exe).name.lower()
                available = (os.path.isfile(exe) and os.access(exe, os.X_OK)) or shutil.which(exe) is not None
            app_id = str(entry.get("id", ""))
            icon_name = str(entry.get("icon", "")).strip() or _DEFAULT_ICON_MAP.get(app_id) or exe_name or "application-x-executable"
            hydrated.append({
                "id": app_id,
                "desktopId": str(entry.get("desktopId", "")),
                "name": str(entry.get("name", "App")),
                "subtitle": str(entry.get("subtitle", "")),
                "category": str(entry.get("category", "APP")),
                "badge": str(entry.get("badge", "•"))[:3],
                "icon": icon_name,
                "accent": str(entry.get("accent", "#64B496")),
                "command": list(cmd),
                "available": available,
            })

        self._apps = hydrated
        if self._system_apps:
            self._mark_favorites_on_system_apps()
            self.systemAppsChanged.emit()
        self.appsChanged.emit()

    @pyqtSlot()
    def refreshSystemApps(self) -> None:
        seen_ids: set[str] = set()
        found: list[dict] = []

        for base_dir in _DESKTOP_DIRS:
            if not base_dir.is_dir():
                continue
            try:
                desktop_files = sorted(base_dir.glob("*.desktop"))
            except OSError:
                continue
            for path in desktop_files:
                desktop_id = path.stem
                if desktop_id in seen_ids:
                    continue
                seen_ids.add(desktop_id)
                parsed = self._parse_desktop_file(path, desktop_id)
                if parsed is not None:
                    found.append(parsed)

        # Deduplicate entries with identical folded name + first executable
        dedup: list[dict] = []
        seen_sig: set[tuple[str, str]] = set()
        for app in sorted(found, key=lambda a: _fold(a["name"])):
            exe = Path(app["command"][0]).name.lower() if app["command"] else ""
            sig = (_fold(app["name"]), exe)
            if sig in seen_sig:
                continue
            seen_sig.add(sig)
            dedup.append(app)

        self._system_apps = dedup
        self._mark_favorites_on_system_apps()
        present_cats = {a["category"] for a in dedup}
        self._categories = [c for c in _CATEGORY_ORDER if c == "Todas" or c in present_cats]
        self.systemAppsChanged.emit()

    @staticmethod
    def _parse_desktop_file(path: Path, desktop_id: str) -> dict | None:
        cp = configparser.ConfigParser(interpolation=None, strict=False)
        try:
            cp.read(path, encoding="utf-8")
        except Exception:
            return None
        if not cp.has_section("Desktop Entry"):
            return None
        sec = cp["Desktop Entry"]
        if sec.get("Type", "").strip() != "Application":
            return None
        if sec.get("NoDisplay", "").strip().lower() == "true":
            return None
        if sec.get("Hidden", "").strip().lower() == "true":
            return None

        name = (sec.get("Name[es]") or sec.get("Name") or "").strip()
        exec_raw = (sec.get("Exec") or "").strip()
        if not name or not exec_raw:
            return None
        # Collapse duplicated words like "Affinity Affinity" from Wine/desktop generators.
        words = name.split()
        if len(words) == 2 and words[0].lower() == words[1].lower():
            name = words[0]
        cmd = _strip_field_codes(exec_raw)
        if not cmd:
            return None
        if sec.get("Terminal", "").strip().lower() == "true":
            cmd = ["konsole", "-e", *cmd]

        generic = (sec.get("GenericName[es]") or sec.get("GenericName") or "").strip()
        comment = (sec.get("Comment[es]") or sec.get("Comment") or "").strip()
        keywords = (sec.get("Keywords[es]") or sec.get("Keywords") or "").strip()
        icon = (sec.get("Icon") or "").strip() or Path(cmd[0]).name.lower() or "application-x-executable"
        category = _map_category(sec.get("Categories", ""))
        raw_sub = generic or comment
        if _fold(raw_sub) in (_fold(name), _fold(category)):
            raw_sub = ""
        search_blob = _fold(f"{name} {generic} {comment} {keywords} {category} {desktop_id}")

        return {
            "desktopId": desktop_id,
            "name": name,
            "subtitle": raw_sub,
            "comment": comment,
            "category": category,
            "icon": icon,
            "command": cmd,
            "search": search_blob,
            "isFavorite": False,
        }

    @pyqtSlot(str, str, result="QVariantList")
    def filterSystemApps(self, category: str, query: str) -> list[dict]:
        cat = (category or "Todas").strip()
        q = _fold(query or "")
        terms = [t for t in q.split() if t]
        out: list[dict] = []
        for app in self._system_apps:
            if cat and cat != "Todas" and app["category"] != cat:
                continue
            if terms and not all(t in app["search"] for t in terms):
                continue
            out.append(app)
        return out

    @pyqtSlot(str)
    def toggleFavorite(self, desktop_id: str) -> None:
        target = next((a for a in self._system_apps if a["desktopId"] == desktop_id), None)
        if target is None:
            return

        # Remove if already in favorites (match by desktopId or exact folded name)
        t_name = _fold(target["name"])
        idx = next(
            (
                i for i, e in enumerate(self._raw_favorites)
                if str(e.get("desktopId", "")).strip() == desktop_id
                or (not e.get("desktopId") and _fold(str(e.get("name", ""))) == t_name)
            ),
            -1,
        )
        if idx >= 0:
            removed_name = str(self._raw_favorites[idx].get("name", target["name"]))
            self._raw_favorites.pop(idx)
            msg = f"Quitada de favoritas: {removed_name}"
        else:
            slug = re.sub(r"[^a-z0-9_]+", "_", _fold(desktop_id or target["name"])).strip("_") or "app"
            existing_ids = {str(e.get("id", "")) for e in self._raw_favorites}
            if slug in existing_ids:
                slug = f"{slug}_sys"
            self._raw_favorites.append({
                "id": slug,
                "desktopId": desktop_id,
                "name": target["name"],
                "subtitle": target["subtitle"][:26],
                "category": target["category"].upper()[:6],
                "badge": target["name"][:2].upper(),
                "icon": target["icon"],
                "accent": "#64B496",
                "command": list(target["command"]),
            })
            msg = f"Agregada a favoritas: {target['name']}"

        try:
            self._config_path.write_text(
                json.dumps({"apps": self._raw_favorites}, indent=2, ensure_ascii=False) + "\n",
                encoding="utf-8",
            )
            self.reload()
            self.notice.emit("ok", msg)
        except Exception as exc:
            self.notice.emit("error", f"No se pudo guardar favoritas: {exc}")

    @staticmethod
    def _spawn(cmd: list[str], label: str) -> tuple[bool, str]:
        try:
            spawn_cmd = ["systemd-run", "--user", "--collect", "--quiet", "--", *cmd] if shutil.which("systemd-run") else cmd
            subprocess.Popen(
                spawn_cmd,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            return True, f"Lanzando {label}"
        except Exception as exc:
            return False, f"Error abriendo {label}: {exc}"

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
        ok, msg = self._spawn(cmd, target["name"])
        self.notice.emit("ok" if ok else "error", msg)

    @pyqtSlot(str)
    def launchDesktopApp(self, desktop_id: str) -> None:
        target = next((a for a in self._system_apps if a["desktopId"] == desktop_id), None)
        if target is None:
            self.notice.emit("warn", f"App no encontrada: {desktop_id}")
            return
        ok, msg = self._spawn(list(target["command"]), target["name"])
        self.notice.emit("ok" if ok else "error", msg)

    @pyqtSlot(str, result=bool)
    def launchBinaryOrApp(self, target: str) -> bool:
        """Launches a configured app ID, desktop ID, or system GUI binary detached via systemd-run."""
        name = (target or "").strip()
        if not name:
            return False
        if any(a["id"] == name for a in self._apps):
            self.launchApp(name)
            return True
        if any(a["desktopId"] == name for a in self._system_apps):
            self.launchDesktopApp(name)
            return True
        resolved = name if (os.path.isfile(name) and os.access(name, os.X_OK)) else shutil.which(name)
        if not resolved:
            self.notice.emit("warn", f"Aplicación no encontrada: {name}")
            return False
        ok, msg = self._spawn([resolved], Path(resolved).name)
        self.notice.emit("ok" if ok else "error", msg)
        return ok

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
            spawn_cmd = cmd if action_id == "lock" else (["systemd-run", "--user", "--collect", "--quiet", "--", *cmd] if shutil.which("systemd-run") else cmd)
            subprocess.Popen(
                spawn_cmd,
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
