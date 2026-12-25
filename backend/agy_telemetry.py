"""AGY CLI telemetry, MCP, plugins, conversations, shared server, and remote-control manager."""

from __future__ import annotations

import json
import re

import psutil
from PyQt6.QtCore import QObject, pyqtSignal

from backend.agy_cli import (
    BRAIN_DIR,
    USAGE_PCT_RE,
    dlog,
    exec_agy,
    run_bg,
    strip_ansi,
)


class AgyTelemetry(QObject):
    """Probes AGY CLI metadata and manages MCP, plugins, conversations, server, and remote control."""

    telemetryChanged = pyqtSignal()
    modelsChanged = pyqtSignal()
    agentsChanged = pyqtSignal()
    mcpChanged = pyqtSignal()
    pluginsChanged = pyqtSignal()
    conversationsChanged = pyqtSignal()
    quotaZeroDetected = pyqtSignal(str)
    notice = pyqtSignal(str, str)

    def __init__(self, debug_bus=None, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._debug = debug_bus

        self._usage_percent: int = -1
        self._usage_label: str = "Consultando..."
        self._usage_reset: str = "--"
        self._remote_status: str = "inactive"
        self._remote_detail: str = "Daemon inactivo"
        self._server_status: str = "inactive"
        self._server_detail: str = "Servidor compartido inactivo"
        self._antigravity_running: bool = False
        self._local_conv_count: int = 0
        self._agy_version: str = "--"

        self._models: list[dict] = [
            {"id": "gemini-helium-low", "label": "Gemini Helium (Low)"},
            {"id": "gemini-helium-medium", "label": "Gemini Helium (Medium)"},
            {"id": "gemini-helium-high", "label": "Gemini Helium (High)"},
            {"id": "gemini-helium-xhigh", "label": "Gemini Helium (XHigh)"},
        ]
        self._agents: list[str] = []
        self._mcp_servers: list[dict] = []
        self._plugins: list[dict] = []
        self._conversations: list[dict] = []
        self._conversations_summary: str = "0 guardadas"

    # ---------- Parsers (static for easy unit testing) ----------
    @staticmethod
    def parse_usage_output(raw: str) -> tuple[int, str, str] | None:
        cleaned = strip_ansi(raw)
        for chunk in re.split(r"[\r\n]+", cleaned):
            line = chunk.strip()
            if not line or line.lower().startswith(("quota", "fetching")):
                continue
            pct_match = USAGE_PCT_RE.search(line)
            if not pct_match:
                continue
            pct = max(0, min(100, int(pct_match.group(1))))
            parts = [p.strip() for p in re.split(r"\t+|\s{2,}", line) if p.strip()]
            if len(parts) >= 4:
                return pct, f"{parts[0]} · {parts[1]}", parts[3][:16]
            if len(parts) >= 3:
                return pct, f"{parts[0]} · {parts[1]}", "--"
            return pct, line[:48], "--"
        return None

    @staticmethod
    def parse_models_output(raw: str) -> list[dict]:
        cleaned = strip_ansi(raw)
        parsed: list[dict] = []
        for chunk in re.split(r"[\r\n]+", cleaned):
            line = chunk.strip()
            if not line or "fetching" in line.lower():
                continue
            if "\t" in line:
                mid, label = line.split("\t", 1)
                mid_s = mid.strip()
                if re.match(r"^[a-zA-Z0-9._:-]+$", mid_s):
                    parsed.append({"id": mid_s, "label": label.strip()})
            else:
                parts = re.split(r"\s{2,}", line, maxsplit=1)
                mid_s = parts[0].strip()
                if not re.match(r"^[a-zA-Z0-9._:-]+$", mid_s):
                    continue
                if len(parts) == 2:
                    parsed.append({"id": mid_s, "label": parts[1].strip()})
                else:
                    parsed.append({"id": mid_s, "label": mid_s})
        return parsed

    @staticmethod
    def parse_agents_output(raw: str) -> list[str]:
        cleaned = strip_ansi(raw)
        names: list[str] = []
        for line in cleaned.splitlines():
            item = line.strip()
            if not item or item.lower().startswith("available agents"):
                continue
            names.append(item)
        return names

    @staticmethod
    def parse_conversations_output(raw: str) -> tuple[str, list[dict]]:
        cleaned = strip_ansi(raw)
        summary = "0 guardadas"
        rows: list[dict] = []
        for raw_line in cleaned.splitlines():
            line = raw_line.strip()
            if not line:
                continue
            if line.lower().startswith("saved conversations:"):
                summary = line.split(":", 1)[1].strip()
                continue
            if line.startswith("ID ") or line.startswith("ID\t") or line.lower().startswith("no saved"):
                continue
            parts = re.split(r"\s{2,}", line, maxsplit=4)
            if len(parts) >= 4 and len(parts[0]) >= 8:
                rows.append({
                    "id": parts[0].strip(),
                    "size": parts[1].strip(),
                    "modified": parts[2].strip(),
                    "status": parts[3].strip(),
                    "title": (parts[4].strip() if len(parts) >= 5 else "(sin título)"),
                })
        return summary, rows

    # ---------- Read-only properties ----------
    @property
    def usagePercent(self) -> int:
        return self._usage_percent

    @property
    def usageLabel(self) -> str:
        return self._usage_label

    @property
    def usageReset(self) -> str:
        return self._usage_reset

    @property
    def remoteStatus(self) -> str:
        return self._remote_status

    @property
    def remoteDetail(self) -> str:
        return self._remote_detail

    @property
    def serverStatus(self) -> str:
        return self._server_status

    @property
    def serverDetail(self) -> str:
        return self._server_detail

    @property
    def antigravityRunning(self) -> bool:
        return self._antigravity_running

    @property
    def localConvCount(self) -> int:
        return self._local_conv_count

    @property
    def agyVersion(self) -> str:
        return self._agy_version

    @property
    def models(self) -> list[dict]:
        return self._models

    @property
    def agents(self) -> list[str]:
        return self._agents

    @property
    def mcpServers(self) -> list[dict]:
        return self._mcp_servers

    @property
    def plugins(self) -> list[dict]:
        return self._plugins

    @property
    def conversations(self) -> list[dict]:
        return self._conversations

    @property
    def conversationsSummary(self) -> str:
        return self._conversations_summary

    # ---------- Refreshers ----------
    def refresh_local_state(self) -> None:
        running = False
        for proc in psutil.process_iter(["name", "cmdline"]):
            try:
                cmd = " ".join(proc.info.get("cmdline") or [])
                name = proc.info.get("name") or ""
                if "antigravity2" in cmd or "/opt/antigravity2/" in cmd or name == "antigravity":
                    running = True
                    break
            except (psutil.NoSuchProcess, psutil.AccessDenied):
                continue

        conv_count = 0
        try:
            if BRAIN_DIR.is_dir():
                conv_count = sum(1 for entry in BRAIN_DIR.iterdir() if entry.is_dir())
        except OSError:
            conv_count = 0

        if running != self._antigravity_running or conv_count != self._local_conv_count:
            self._antigravity_running = running
            self._local_conv_count = conv_count
            self.telemetryChanged.emit()

    def refresh_version(self) -> None:
        def worker() -> None:
            rc, out, err = exec_agy(["--version"], timeout=5.0)
            if rc == 0 and out.strip():
                self._agy_version = out.strip().splitlines()[0]
                self.telemetryChanged.emit()
            elif rc != 0:
                dlog(self._debug, "WARN", "AGY", f"--version falló ({rc}): {err[:120]}")

        run_bg(worker)

    def refresh_usage(self) -> None:
        def worker() -> None:
            rc, out, err = exec_agy(["usage"], timeout=15.0)
            if rc == 0 and out.strip():
                parsed = self.parse_usage_output(out)
                if parsed is not None:
                    pct, label, reset = parsed
                    self._usage_percent = pct
                    self._usage_label = label
                    self._usage_reset = reset
                    if pct == 0:
                        self.quotaZeroDetected.emit("Quota 0%")
                else:
                    lines = [ln.strip() for ln in re.split(r"[\r\n]+", strip_ansi(out)) if ln.strip()]
                    self._usage_label = (lines[-1] if lines else "Sin datos")[:48]
                self.telemetryChanged.emit()
            else:
                msg = (strip_ansi(err or out) or "Error consultando cuota").strip().splitlines()[0]
                self._usage_label = msg[:48]
                dlog(self._debug, "WARN", "USAGE", f"usage rc={rc}: {msg[:140]}")
                self.telemetryChanged.emit()

        run_bg(worker)

    def refresh_models(self) -> None:
        def worker() -> None:
            rc, out, err = exec_agy(["models"], timeout=15.0)
            if rc != 0:
                dlog(self._debug, "WARN", "MODELS", f"models rc={rc}: {strip_ansi(err)[:140]}")
                return
            parsed = self.parse_models_output(out)
            if parsed:
                self._models = parsed
                self.modelsChanged.emit()

        run_bg(worker)

    def refresh_agents(self) -> None:
        def worker() -> None:
            rc, out, err = exec_agy(["agents"], timeout=10.0)
            if rc != 0:
                dlog(self._debug, "WARN", "AGENTS", f"agents rc={rc}: {strip_ansi(err)[:140]}")
                return
            self._agents = self.parse_agents_output(out)
            self.agentsChanged.emit()

        run_bg(worker)

    def refresh_mcp(self) -> None:
        def worker() -> None:
            rc, out, err = exec_agy(["mcp", "list"], timeout=12.0)
            if rc != 0:
                dlog(self._debug, "WARN", "MCP", f"mcp list rc={rc}: {strip_ansi(err)[:140]}")
                return
            servers: list[dict] = []
            for raw in strip_ansi(out).splitlines():
                line = raw.strip()
                if not line or line.startswith("NAME"):
                    continue
                parts = re.split(r"\s{2,}", line, maxsplit=3)
                if len(parts) < 3:
                    continue
                name, stype, status = parts[0].strip(), parts[1].strip(), parts[2].strip()
                cmd = parts[3].strip() if len(parts) >= 4 else ""
                servers.append({
                    "name": name,
                    "type": stype,
                    "status": status,
                    "enabled": status.lower() == "enabled",
                    "command": cmd,
                })
            self._mcp_servers = servers
            self.mcpChanged.emit()

        run_bg(worker)

    def toggle_mcp(self, name: str, enable: bool) -> None:
        action = "enable" if enable else "disable"

        def worker() -> None:
            rc, out, err = exec_agy(["mcp", action, name], timeout=12.0)
            if rc == 0:
                msg = f"MCP {name}: {'activado' if enable else 'desactivado'}"
                dlog(self._debug, "OK", "MCP", msg)
                self.notice.emit("ok", msg)
            else:
                detail = (strip_ansi(err or out) or "error").strip().splitlines()[0]
                dlog(self._debug, "ERROR", "MCP", f"MCP {name} {action}: {detail}")
                self.notice.emit("error", f"MCP {name}: {detail}")
            self.refresh_mcp()

        run_bg(worker)

    def refresh_plugins(self) -> None:
        def worker() -> None:
            rc, out, err = exec_agy(["plugin", "list", "--json"], timeout=12.0)
            if rc != 0:
                dlog(self._debug, "WARN", "PLUGIN", f"plugin list rc={rc}: {strip_ansi(err)[:140]}")
                return
            try:
                data = json.loads(out)
            except json.JSONDecodeError as exc:
                dlog(self._debug, "WARN", "PLUGIN", f"plugin JSON inválido: {exc}")
                return
            items: list[dict] = []
            if isinstance(data, list):
                for p in data:
                    if not isinstance(p, dict):
                        continue
                    skills = p.get("skills") if isinstance(p.get("skills"), list) else []
                    items.append({
                        "name": str(p.get("name", "")),
                        "enabled": bool(p.get("enabled", False)),
                        "version": str(p.get("version", "")),
                        "source": str(p.get("source", "")),
                        "skillsCount": len(skills),
                    })
            self._plugins = items
            self.pluginsChanged.emit()

        run_bg(worker)

    def toggle_plugin(self, name: str, enable: bool) -> None:
        action = "enable" if enable else "disable"

        def worker() -> None:
            rc, out, err = exec_agy(["plugin", action, name], timeout=15.0)
            if rc == 0:
                msg = f"Plugin {name}: {'activado' if enable else 'desactivado'}"
                dlog(self._debug, "OK", "PLUGIN", msg)
                self.notice.emit("ok", msg)
            else:
                detail = (strip_ansi(err or out) or "error").strip().splitlines()[0]
                dlog(self._debug, "ERROR", "PLUGIN", f"plugin {name} {action}: {detail}")
                self.notice.emit("error", f"Plugin {name}: {detail}")
            self.refresh_plugins()

        run_bg(worker)

    def refresh_conversations(self) -> None:
        def worker() -> None:
            rc, out, err = exec_agy(["conversations", "list"], timeout=12.0)
            if rc != 0:
                dlog(self._debug, "WARN", "CONV", f"conversations list rc={rc}: {strip_ansi(err)[:140]}")
                return
            summary, rows = self.parse_conversations_output(out)
            self._conversations_summary = summary
            self._conversations = rows
            self.conversationsChanged.emit()

        run_bg(worker)

    def compact_conversations(self) -> None:
        def worker() -> None:
            rc, out, err = exec_agy(["conversations", "compact", "--yes"], timeout=30.0)
            msg = (strip_ansi(out or err).strip().splitlines() or [f"compact rc={rc}"])[0]
            if rc == 0:
                dlog(self._debug, "OK", "CONV", f"Compactadas: {msg[:100]}")
                self.notice.emit("ok", f"Conversaciones: {msg[:68]}")
            else:
                dlog(self._debug, "ERROR", "CONV", f"compact falló: {msg[:120]}")
                self.notice.emit("error", f"Compactar: {msg[:68]}")
            self.refresh_conversations()

        run_bg(worker)

    def clean_conversation(self, conv_id: str) -> None:
        cid = conv_id.strip()
        if not cid:
            return

        def worker() -> None:
            rc, out, err = exec_agy(["conversations", "clean", "--yes", cid], timeout=20.0)
            msg = (strip_ansi(out or err).strip().splitlines() or [f"clean rc={rc}"])[0]
            if rc == 0:
                dlog(self._debug, "OK", "CONV", f"Eliminada {cid[:12]}")
                self.notice.emit("ok", f"Conversación eliminada: {cid[:8]}")
            else:
                dlog(self._debug, "ERROR", "CONV", f"clean {cid[:12]} falló: {msg[:120]}")
                self.notice.emit("error", f"Eliminar: {msg[:68]}")
            self.refresh_conversations()

        run_bg(worker)

    def refresh_remote_status(self) -> None:
        def worker() -> None:
            rc, out, err = exec_agy(["remote-control", "status"], timeout=8.0)
            text = strip_ansi(out + "\n" + err).strip()
            low = text.lower()
            if "active" in low and "inactive" not in low:
                self._remote_status = "active"
                self._remote_detail = "Daemon activo"
            elif rc == 0 and "inactive" in low:
                self._remote_status = "inactive"
                self._remote_detail = "Daemon inactivo"
            else:
                self._remote_status = "unknown"
                self._remote_detail = (text.splitlines()[0] if text else "Sin estado")[:40]
                dlog(self._debug, "WARN", "REMOTE", f"remote-control rc={rc}: {text[:120]}")
            self.telemetryChanged.emit()

        run_bg(worker)

    def remote_control_action(self, action: str) -> None:
        if action not in ("start", "stop", "status"):
            return

        def worker() -> None:
            rc, out, err = exec_agy(["remote-control", action], timeout=15.0)
            msg = (strip_ansi(out or err).strip().splitlines() or [f"remote-control {action} ({rc})"])[0]
            level = "OK" if rc == 0 else "ERROR"
            dlog(self._debug, level, "REMOTE", f"{action}: {msg[:140]}")
            self.notice.emit("ok" if rc == 0 else "error", f"Remote Control: {msg[:72]}")
            self.refresh_remote_status()

        run_bg(worker)

    def refresh_server_status(self) -> None:
        def worker() -> None:
            rc, out, err = exec_agy(["server", "status"], timeout=8.0)
            text = strip_ansi(out + "\n" + err).strip()
            low = text.lower()
            if ("running" in low or "active" in low) and "not running" not in low and "inactive" not in low:
                self._server_status = "active"
                self._server_detail = (text.splitlines()[0] if text else "Servidor activo")[:44]
            elif "inactive" in low or "not running" in low or rc == 0:
                self._server_status = "inactive"
                self._server_detail = "Servidor compartido inactivo"
            else:
                self._server_status = "unknown"
                self._server_detail = (text.splitlines()[0] if text else "Sin estado")[:44]
                dlog(self._debug, "WARN", "SERVER", f"server status rc={rc}: {text[:120]}")
            self.telemetryChanged.emit()

        run_bg(worker)

    def server_action(self, action: str) -> None:
        if action not in ("start", "stop", "restart", "status"):
            return

        def worker() -> None:
            rc, out, err = exec_agy(["server", action], timeout=20.0)
            msg = (strip_ansi(out or err).strip().splitlines() or [f"server {action} ({rc})"])[0]
            dlog(self._debug, "OK" if rc == 0 else "ERROR", "SERVER", f"{action}: {msg[:140]}")
            self.notice.emit("ok" if rc == 0 else "error", f"AGY Server ({action}): {msg[:68]}")
            self.refresh_server_status()

        run_bg(worker)
