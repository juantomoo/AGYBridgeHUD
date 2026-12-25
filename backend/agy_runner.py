"""AGY CLI streaming prompt runner with critical-action guard and permission modes."""

from __future__ import annotations

import json
import os
import re
from pathlib import Path

from PyQt6.QtCore import QObject, QProcess, QTimer, pyqtSignal

from backend.agy_cli import (
    MODEL_EFFORT_RE,
    QUOTA_ERROR_RE,
    dlog,
    find_agy_bin,
)


_CRITICAL_PATTERNS: list[tuple[re.Pattern[str], str]] = [
    (re.compile(r"\brm\s+(-[a-zA-Z]*r[a-zA-Z]*f|-[a-zA-Z]*f[a-zA-Z]*r)\b", re.IGNORECASE), "Borrado recursivo forzado (rm -rf)"),
    (re.compile(r"\b(mkfs(\.\w+)?|wipefs|fdisk|parted|sgdisk|dd\s+if=|cryptsetup\s+luksFormat|shred)\b", re.IGNORECASE), "Operación destructiva sobre disco o particiones"),
    (re.compile(r"\b(shutdown|poweroff|reboot|halt|systemctl\s+(reboot|poweroff|halt|rescue|emergency))\b", re.IGNORECASE), "Apagado o reinicio del sistema"),
    (re.compile(r"\bsystemctl\s+(disable|mask)\b", re.IGNORECASE), "Deshabilitar o enmascarar servicio systemd"),
    (re.compile(r"\b(chmod|chown)\s+(-R\s+)?(777|000)\s+/\b", re.IGNORECASE), "Cambio masivo de permisos en raíz del sistema"),
    (re.compile(r"\b(drop\s+(database|table)|truncate\s+table)\b", re.IGNORECASE), "Eliminación irreversible en base de datos"),
    (re.compile(r"\b(git\s+push\s+.*(--force|-f)\b|git\s+reset\s+--hard\b)", re.IGNORECASE), "Operación destructiva en Git"),
    (re.compile(r"\b(dnf\s+remove|rpm\s+-e)\b", re.IGNORECASE), "Desinstalación de paquetes del sistema"),
]


class AgyRunner(QObject):
    """Runs `agy --output-format stream-json` turns and guards destructive prompts."""

    outputChanged = pyqtSignal()
    stateChanged = pyqtSignal()
    configChanged = pyqtSignal()
    criticalChanged = pyqtSignal()
    turnFinished = pyqtSignal(int, bool)  # (exit_code, quota_triggered)
    replyReady = pyqtSignal(str)
    quotaErrorDetected = pyqtSignal(str)
    notice = pyqtSignal(str, str)

    SAFE_ALLOWLIST = [
        "command(ls)", "command(pwd)", "command(cat)", "command(head)", "command(tail)",
        "command(find)", "command(grep)", "command(rg)", "command(wc)", "command(tree)",
        "command(stat)", "command(uname)", "command(df)", "command(free)", "command(ps)",
        "command(git status)", "command(git log)", "command(git diff)", "command(git branch)",
        "command(git show)", "command(which)", "command(echo)", "command(lsblk)", "command(ip)",
        "command(sensors)", "command(hostname)", "command(date)", "command(whoami)",
        "command(nmcli general status)", "command(nmcli radio)", "command(bluetoothctl show)",
        "command(agy --version)", "command(agy mcp list)", "command(agy models)",
        "command(agy agents)", "command(agy usage)", "command(agy remote-control status)",
        "command(agy server status)", "command(agy conversations list)", "command(agy plugin list)",
    ]

    def __init__(self, settings_path: Path, debug_bus=None, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._settings_path = settings_path
        self._debug = debug_bus
        self._settings = self._load_settings()

        self._active_model: str = self._settings.get("defaultModel", "gemini-helium-medium")
        self._active_effort: str = self._settings.get("defaultEffort", "medium")
        model_effort = self.extract_model_effort(self._active_model)
        if model_effort:
            self._active_effort = model_effort

        self._active_mode: str = self._settings.get("defaultMode", "auto")
        # Default "auto" grants unrestricted local administration as requested, with critical-action guard.
        perm_default = self._settings.get("permissionMode", "auto")
        if perm_default not in ("auto", "sandbox", "safe"):
            perm_default = "auto"
        self._permission_mode: str = perm_default
        self._always_on_top: bool = bool(self._settings.get("alwaysOnTop", False))
        self._resume_enabled: bool = bool(self._settings.get("resumeEnabled", True))
        self._active_agent: str = str(self._settings.get("defaultAgent", ""))
        self._active_project: str = str(self._settings.get("defaultProject", ""))

        self._active_workspace: str = self._settings.get(
            "defaultWorkspace", str(Path.home() / "Datos" / "Datos Juan" / "ProyectosSoftware")
        )
        self._workspaces: list[str] = list(self._settings.get("workspaces", [self._active_workspace]))

        self._busy: bool = False
        self._active_task_label: str = "En espera"
        self._output_log: str = "[PUENTE AGY] Listo. Selecciona una acción rápida o envía una orden táctica.\n"
        self._stdout_buffer: str = ""
        self._streamed_any: bool = False
        self._tool_count_in_turn: int = 0
        self._saw_auto_deny: bool = False
        self._deny_kind: str = "command"
        self._quota_in_turn: bool = False
        self._skipping_unsandboxed_warn: bool = False
        self._turn_reply_buf: str = ""
        self._last_conversation_id: str = ""

        self._pending_critical_prompt: str = ""
        self._pending_critical_reason: str = ""

        self._proc = QProcess(self)
        self._proc.readyReadStandardOutput.connect(self._on_proc_stdout)
        self._proc.readyReadStandardError.connect(self._on_proc_stderr)
        self._proc.finished.connect(self._on_proc_finished)
        self._proc.errorOccurred.connect(self._on_proc_error)

    # ---------- Static helpers ----------
    @staticmethod
    def extract_model_effort(model_id: str) -> str:
        match = MODEL_EFFORT_RE.match(model_id or "")
        return match.group(2) if match else ""

    @staticmethod
    def model_base(model_id: str) -> str:
        match = MODEL_EFFORT_RE.match(model_id or "")
        return match.group(1) if match else (model_id or "")

    @staticmethod
    def detect_critical_action(prompt: str) -> str:
        for pat, reason in _CRITICAL_PATTERNS:
            if pat.search(prompt or ""):
                return reason
        return ""

    # ---------- Settings persistence ----------
    def _load_settings(self) -> dict:
        try:
            return json.loads(self._settings_path.read_text(encoding="utf-8"))
        except Exception:
            return {}

    def save_settings(self) -> None:
        self._settings["defaultModel"] = self._active_model
        self._settings["defaultEffort"] = self._active_effort
        self._settings["defaultMode"] = self._active_mode
        self._settings["permissionMode"] = self._permission_mode
        self._settings["alwaysOnTop"] = self._always_on_top
        self._settings["resumeEnabled"] = self._resume_enabled
        self._settings["defaultAgent"] = self._active_agent
        self._settings["defaultProject"] = self._active_project
        self._settings["defaultWorkspace"] = self._active_workspace
        self._settings["workspaces"] = self._workspaces
        try:
            self._settings_path.parent.mkdir(parents=True, exist_ok=True)
            self._settings_path.write_text(
                json.dumps(self._settings, indent=2, ensure_ascii=False) + "\n",
                encoding="utf-8",
            )
        except OSError as exc:
            dlog(self._debug, "WARN", "CFG", f"No se pudo guardar settings.json: {exc}")

    def reconcile_model(self, models: list[dict]) -> None:
        if models and not any(m["id"] == self._active_model for m in models):
            self._active_model = models[0]["id"]
            me = self.extract_model_effort(self._active_model)
            if me:
                self._active_effort = me
            self.save_settings()
            self.configChanged.emit()

    # ---------- Properties ----------
    @property
    def activeModel(self) -> str:
        return self._active_model

    @property
    def activeEffort(self) -> str:
        return self._active_effort

    @property
    def activeMode(self) -> str:
        return self._active_mode

    @property
    def permissionMode(self) -> str:
        return self._permission_mode

    @property
    def alwaysOnTop(self) -> bool:
        return self._always_on_top

    @property
    def resumeEnabled(self) -> bool:
        return self._resume_enabled

    @property
    def activeAgent(self) -> str:
        return self._active_agent

    @property
    def activeProject(self) -> str:
        return self._active_project

    @property
    def activeWorkspace(self) -> str:
        return self._active_workspace

    @property
    def workspaces(self) -> list[str]:
        return self._workspaces

    @property
    def busy(self) -> bool:
        return self._busy

    @property
    def activeTaskLabel(self) -> str:
        return self._active_task_label

    @property
    def outputLog(self) -> str:
        return self._output_log

    @property
    def lastConversationId(self) -> str:
        return self._last_conversation_id

    @property
    def criticalPending(self) -> bool:
        return bool(self._pending_critical_prompt)

    @property
    def criticalReason(self) -> str:
        return self._pending_critical_reason

    @property
    def criticalPromptPreview(self) -> str:
        return self._pending_critical_prompt[:220]

    # ---------- Setters ----------
    def set_model(self, model_id: str) -> None:
        if model_id and model_id != self._active_model:
            self._active_model = model_id
            me = self.extract_model_effort(model_id)
            if me:
                self._active_effort = me
            self.save_settings()
            self.configChanged.emit()

    def set_effort(self, effort: str, models: list[dict]) -> None:
        if effort not in ("none", "low", "medium", "high", "xhigh", "max"):
            return
        self._active_effort = effort
        if self.extract_model_effort(self._active_model):
            candidate = f"{self.model_base(self._active_model)}-{effort}"
            if any(m["id"] == candidate for m in models):
                self._active_model = candidate
        self.save_settings()
        self.configChanged.emit()

    def set_mode(self, mode: str) -> None:
        if mode in ("plan", "accept-edits", "auto"):
            self._active_mode = mode
            self.save_settings()
            self.configChanged.emit()

    def set_permission_mode(self, perm: str) -> None:
        if perm not in ("auto", "sandbox", "safe"):
            return
        if perm != self._permission_mode:
            self._permission_mode = perm
            self.save_settings()
            self.configChanged.emit()
            labels = {
                "auto": "ADMIN sin bloqueos (confirmación en acciones críticas)",
                "sandbox": "Sandbox restringido (--sandbox)",
                "safe": "Modo seguro: solo allowlist de lectura",
            }
            level = "warn" if perm == "auto" else "ok"
            dlog(self._debug, level.upper(), "AGY", f"Permisos -> {perm}")
            self.notice.emit(level, labels[perm])

    def set_always_on_top(self, enabled: bool) -> None:
        val = bool(enabled)
        if val != self._always_on_top:
            self._always_on_top = val
            self.save_settings()
            self.configChanged.emit()

    def set_resume_enabled(self, enabled: bool) -> None:
        val = bool(enabled)
        if val != self._resume_enabled:
            self._resume_enabled = val
            self.save_settings()
            self.configChanged.emit()
            dlog(self._debug, "INFO", "AGY", f"Memoria continua (--resume) -> {'ON' if val else 'OFF'}")

    def set_agent(self, agent_name: str) -> None:
        val = (agent_name or "").strip()
        if val != self._active_agent:
            self._active_agent = val
            self.save_settings()
            self.configChanged.emit()

    def set_project(self, project_name: str) -> None:
        val = (project_name or "").strip()
        if val != self._active_project:
            self._active_project = val
            self.save_settings()
            self.configChanged.emit()

    def set_workspace(self, path: str) -> None:
        expanded = os.path.expanduser(path.strip())
        if os.path.isdir(expanded):
            self._active_workspace = expanded
            if expanded not in self._workspaces:
                self._workspaces.append(expanded)
            self.save_settings()
            self.configChanged.emit()
            self.notice.emit("ok", f"Workspace activo: {Path(expanded).name}")
        else:
            self.notice.emit("warn", f"Carpeta no encontrada: {expanded}")

    def new_session(self) -> None:
        self._last_conversation_id = ""
        self.stateChanged.emit()
        self.append_output("\n[SESIÓN] Memoria reiniciada — la próxima orden abre una conversación nueva.\n")
        self.notice.emit("ok", "Nueva sesión AGY lista")
        dlog(self._debug, "INFO", "AGY", "Sesión reiniciada (ID limpiado)")

    def open_conversation(self, conv_id: str) -> None:
        cid = conv_id.strip()
        if not cid:
            return
        self._last_conversation_id = cid
        self._resume_enabled = True
        self.save_settings()
        self.stateChanged.emit()
        self.configChanged.emit()
        self.append_output(f"\n[SESIÓN] Conversación cargada para retomar: {cid[:12]}\n")
        self.notice.emit("ok", f"Retomando {cid[:8]}")
        dlog(self._debug, "INFO", "CONV", f"Seleccionada para --resume: {cid[:12]}")

    def clear_output(self) -> None:
        self._output_log = "[PUENTE AGY] Consola limpia.\n"
        self.outputChanged.emit()

    def append_output(self, chunk: str) -> None:
        self._output_log += chunk
        if len(self._output_log) > 24000:
            self._output_log = "...(salida anterior truncada)...\n" + self._output_log[-20000:]
        self.outputChanged.emit()

    # ---------- Critical-action confirmation ----------
    def confirm_critical_prompt(self) -> None:
        if not self._pending_critical_prompt:
            return
        prompt = self._pending_critical_prompt
        self._pending_critical_prompt = ""
        self._pending_critical_reason = ""
        self.criticalChanged.emit()
        dlog(self._debug, "WARN", "GUARD", "Acción crítica confirmada por el usuario")
        self.send_prompt(prompt, force=True)

    def cancel_critical_prompt(self) -> None:
        if not self._pending_critical_prompt:
            return
        self._pending_critical_prompt = ""
        self._pending_critical_reason = ""
        self.criticalChanged.emit()
        self.append_output("\n[GUARDIA CRÍTICA] Orden cancelada antes de ejecutarse.\n")
        self.notice.emit("ok", "Orden crítica cancelada")
        dlog(self._debug, "INFO", "GUARD", "Acción crítica cancelada")

    # ---------- Prompt execution ----------
    def send_prompt(self, prompt: str, force: bool = False) -> None:
        text = (prompt or "").strip()
        if not text:
            return
        if self._busy:
            self.notice.emit("warn", "Ya hay una tarea AGY en ejecución. Usa PARADA para cancelarla.")
            return

        if self._permission_mode == "auto" and not force:
            reason = self.detect_critical_action(text)
            if reason:
                self._pending_critical_prompt = text
                self._pending_critical_reason = reason
                self.criticalChanged.emit()
                dlog(self._debug, "WARN", "GUARD", f"Pausada por acción crítica: {reason}")
                self.notice.emit("warn", f"Confirmación crítica requerida: {reason}")
                return

        args = [
            "--output-format", "stream-json",
            "--model", self._active_model,
            "--mode", self._active_mode,
        ]
        if not self.extract_model_effort(self._active_model):
            args.extend(["--effort", self._active_effort])

        if self._permission_mode == "auto":
            args.append("--dangerously-skip-permissions")
        elif self._permission_mode == "sandbox":
            args.append("--sandbox")
            args.extend(["--settings", json.dumps({"permissions": {"allow": self.SAFE_ALLOWLIST}})])
        else:
            args.extend(["--settings", json.dumps({"permissions": {"allow": self.SAFE_ALLOWLIST}})])

        if self._active_agent:
            args.extend(["--agent", self._active_agent])
        if self._active_project:
            args.extend(["--project", self._active_project])
        if self._resume_enabled and self._last_conversation_id:
            args.extend(["--resume", self._last_conversation_id])
        if os.path.isdir(self._active_workspace):
            args.extend(["--add-dir", self._active_workspace])

        effective_prompt = text
        if self._permission_mode == "auto":
            env_hint = (
                "[HUD Linux KDE Wayland — Para abrir aplicaciones GUI y que permanezcan abiertas al terminar tu turno, "
                "usa SIEMPRE `systemd-run --user --collect <binario>` (nunca `nohup ... &` dentro de tu shell). "
                "Si prefieres, también puedes usar `ctl.py` del HUD.]\n\n"
            )
            effective_prompt = env_hint + text
        elif self._permission_mode == "safe":
            env_hint = (
                "[HUD headless PERMISOS:SEGURO — Prefiere find_by_name, read_file y grep_search; "
                "usa solo comandos simples sin &&, ;, |, redirecciones ni bucles for; "
                "las herramientas MCP no están en allowlist automática; "
                "si una herramienta es denegada, responde igualmente con lo disponible. "
                "Entorno: Linux Fedora KDE Wayland · "
                "CLI nativas: qdbus-qt6, gdbus, nmcli, bluetoothctl, wpctl, wl-copy, wl-paste, notify-send, spectacle, systemctl, kdeconnect-cli, ffmpeg, espeak-ng.]\n\n"
            )
            effective_prompt = env_hint + text

        args.append(f"--print={effective_prompt}")

        self._stdout_buffer = ""
        self._streamed_any = False
        self._tool_count_in_turn = 0
        self._saw_auto_deny = False
        self._deny_kind = "command"
        self._quota_in_turn = False
        self._skipping_unsandboxed_warn = False
        self._turn_reply_buf = ""
        self._busy = True

        perm_tag = {"auto": " · ADMIN", "sandbox": " · SANDBOX", "safe": " · SEGURO"}[self._permission_mode]
        mem_tag = " · ↻" if (self._resume_enabled and self._last_conversation_id) else ""
        self._active_task_label = f"{self._active_mode.upper()} · {self._active_effort}{perm_tag}"
        self.append_output(f"\n▶ [{self._active_model} | {self._active_mode}{perm_tag}{mem_tag}] {text}\n")
        dlog(
            self._debug,
            "INFO",
            "AGY",
            f"sendPrompt model={self._active_model} mode={self._active_mode} perm={self._permission_mode} "
            f"resume={bool(self._resume_enabled and self._last_conversation_id)} agent={self._active_agent or '-'}",
        )
        self.stateChanged.emit()

        self._proc.setWorkingDirectory(
            self._active_workspace if os.path.isdir(self._active_workspace) else str(Path.home())
        )
        self._proc.start(find_agy_bin(), args)

    def kill_active(self) -> None:
        if self._proc.state() == QProcess.ProcessState.NotRunning:
            self.notice.emit("warn", "No hay ningún agente AGY activo lanzado desde el puente")
            return
        self.append_output("\n[KILL SWITCH] Deteniendo proceso AGY...\n")
        self._proc.terminate()
        QTimer.singleShot(1200, self._force_kill_if_running)
        self.notice.emit("warn", "Señal de parada enviada al agente AGY")

    def shutdown(self) -> None:
        if self._proc.state() != QProcess.ProcessState.NotRunning:
            self._proc.terminate()
            if not self._proc.waitForFinished(700):
                self._proc.kill()
                self._proc.waitForFinished(300)

    def _force_kill_if_running(self) -> None:
        if self._proc.state() != QProcess.ProcessState.NotRunning:
            self._proc.kill()

    # ---------- Stream parsing ----------
    def _on_proc_stdout(self) -> None:
        raw = bytes(self._proc.readAllStandardOutput()).decode("utf-8", errors="replace")
        self._stdout_buffer += raw
        while "\n" in self._stdout_buffer:
            line, self._stdout_buffer = self._stdout_buffer.split("\n", 1)
            self._handle_stream_line(line.strip())

    def _handle_stream_line(self, line: str) -> None:
        if not line:
            return
        try:
            evt = json.loads(line)
        except json.JSONDecodeError:
            self.append_output(line + "\n")
            return

        if not isinstance(evt, dict):
            self.append_output(str(evt) + "\n")
            return

        step_obj = evt.get("step_update") if isinstance(evt.get("step_update"), dict) else None
        result_obj = evt.get("result") if isinstance(evt.get("result"), dict) else None

        conv_id = (
            evt.get("conversation_id")
            or evt.get("session_id")
            or (step_obj.get("conversation_id") if step_obj else None)
            or (result_obj.get("conversation_id") if result_obj else None)
        )
        if conv_id and str(conv_id) != self._last_conversation_id:
            self._last_conversation_id = str(conv_id)
            self.stateChanged.emit()

        evt_type = str(evt.get("event") or evt.get("type") or "").lower()

        if evt_type == "init":
            dlog(self._debug, "INFO", "AGY", f"Sesión init conv={str(conv_id or '')[:12]}")
            return

        if evt_type == "step_update" and step_obj is not None:
            step_type = str(step_obj.get("step_type") or "").lower()
            state = str(step_obj.get("state") or "").upper()
            delta = step_obj.get("text_delta")
            if isinstance(delta, str) and delta:
                self._streamed_any = True
                self._turn_reply_buf += delta
                self.append_output(delta)
            elif step_type not in ("", "user_input", "agent_response") and state == "ACTIVE":
                self._tool_count_in_turn += 1
                tool_name = str(step_obj.get("tool_name") or step_type)
                info = step_obj.get("tool_info") if isinstance(step_obj.get("tool_info"), dict) else {}
                params = info.get("parameters") if isinstance(info.get("parameters"), dict) else {}
                detail = (
                    params.get("CommandLine")
                    or params.get("Path")
                    or params.get("AbsolutePath")
                    or params.get("Query")
                    or ""
                )
                detail_str = str(detail).strip().replace("\n", " ")
                if len(detail_str) > 64:
                    detail_str = detail_str[:61] + "..."
                line_out = f"[TOOL] {tool_name}{' · ' + detail_str if detail_str else ''}"
                self.append_output(line_out + "\n")
                dlog(self._debug, "TOOL", "AGY", line_out)
            elif step_type not in ("", "user_input", "agent_response") and state == "ERROR":
                dlog(self._debug, "WARN", "AGY", f"Tool error: {step_obj.get('tool_name') or step_type}")
            return

        if evt_type == "result" and result_obj is not None:
            status = str(result_obj.get("status") or "").upper()
            resp = result_obj.get("response")
            has_resp = isinstance(resp, str) and bool(resp.strip())
            if not self._streamed_any and has_resp:
                self._streamed_any = True
                self._turn_reply_buf = resp
                self.append_output(resp if resp.endswith("\n") else resp + "\n")
            err_msg = result_obj.get("error")
            if err_msg:
                self.append_output(f"[ERROR] {err_msg}\n")
                dlog(self._debug, "ERROR", "AGY", str(err_msg))
                if QUOTA_ERROR_RE.search(str(err_msg)):
                    self._quota_in_turn = True
                    self.quotaErrorDetected.emit(str(err_msg))
            elif not self._streamed_any and not has_resp and (self._tool_count_in_turn > 0 or self._saw_auto_deny) and self._permission_mode != "auto":
                if self._deny_kind == "mcp":
                    warn = (
                        "[AVISO] Una llamada MCP fue auto-denegada en modo "
                        f"{self._permission_mode.upper()} (se requieren reglas mcp(...) o modo ADMIN)."
                    )
                else:
                    warn = (
                        "[AVISO] El turno terminó sin respuesta final tras intentar un comando no permitido en "
                        f"{self._permission_mode.upper()} (comandos encadenados con &&, ;, | o bucles for). "
                        "Cambia a ADMIN (con guardia crítica) o reformula en pasos simples."
                    )
                self.append_output(warn + "\n")
                dlog(self._debug, "WARN", "AGY", f"Turno vacío por auto-denegación ({self._deny_kind})")
            dur = result_obj.get("duration_seconds")
            usage = result_obj.get("usage") if isinstance(result_obj.get("usage"), dict) else {}
            total_tok = usage.get("total_tokens")
            meta = [m for m in [
                status or None,
                f"{dur:.1f}s" if isinstance(dur, (int, float)) else None,
                f"{total_tok:,} tok" if isinstance(total_tok, int) else None,
            ] if m]
            if meta:
                summary = " · ".join(meta)
                self.append_output(f"[{summary}]\n")
                dlog(self._debug, "OK" if status == "SUCCESS" else "ERROR", "AGY", f"result: {summary}")
            return

        text = self._extract_text(evt)
        if evt_type in ("tool_use", "tool_call"):
            tool_name = evt.get("name") or evt.get("tool") or "tool"
            self.append_output(f"[TOOL] {tool_name}\n")
        elif evt_type == "error":
            err_text = text or str(evt)
            self.append_output(f"[ERROR] {err_text}\n")
            if QUOTA_ERROR_RE.search(err_text):
                self._quota_in_turn = True
                self.quotaErrorDetected.emit(err_text)
        elif text:
            if not text.endswith("\n") and evt_type in ("result", "assistant", "message"):
                text += "\n"
            self.append_output(text)

    @staticmethod
    def _extract_text(evt: dict) -> str:
        for key in ("delta", "text", "result", "response", "content"):
            val = evt.get(key)
            if isinstance(val, str) and val:
                return val
            if isinstance(val, dict):
                inner = val.get("text") or val.get("content")
                if isinstance(inner, str) and inner:
                    return inner
        msg = evt.get("message")
        if isinstance(msg, dict):
            content = msg.get("content")
            if isinstance(content, str):
                return content
            if isinstance(content, list):
                return "".join(
                    str(c.get("text", ""))
                    for c in content
                    if isinstance(c, dict) and c.get("type") == "text"
                )
        return ""

    def _on_proc_stderr(self) -> None:
        raw = bytes(self._proc.readAllStandardError()).decode("utf-8", errors="replace").strip()
        if not raw:
            return
        # Collapse multi-line deprecated "unsandboxed" permission warnings so they never spam the console.
        if 'invalid "unsandboxed" permission rules' in raw.lower():
            self._skipping_unsandboxed_warn = True
            self.append_output("[STDERR] (aviso de reglas 'unsandboxed' obsoletas en ~/.gemini/config/config.json omitido)\n")
            dlog(self._debug, "WARN", "AGY-ERR", "Reglas 'unsandboxed' obsoletas en ~/.gemini/config/config.json (omitidas)")
            return
        if self._skipping_unsandboxed_warn:
            if "replace \"unsandboxed\" with \"command\"" in raw.lower() or "use /permissions" in raw.lower():
                self._skipping_unsandboxed_warn = False
            return
        low = raw.lower()
        if "auto-denied" in low:
            self._saw_auto_deny = True
            self._deny_kind = "mcp" if '"mcp"' in low or "mcp permission" in low else "command"
            dlog(self._debug, "WARN", "AGY", f"Permiso auto-denegado ({self._deny_kind})")
        self.append_output(f"[STDERR] {raw}\n")
        dlog(self._debug, "WARN", "AGY-ERR", raw[:300])
        if QUOTA_ERROR_RE.search(raw):
            self._quota_in_turn = True
            self.quotaErrorDetected.emit(raw)

    def _on_proc_finished(self, exit_code: int, _exit_status) -> None:
        if self._stdout_buffer.strip():
            self._handle_stream_line(self._stdout_buffer.strip())
            self._stdout_buffer = ""
        self._busy = False
        self._active_task_label = "En espera"
        self.append_output(f"\n■ Finalizado (exit {exit_code})\n")
        self.stateChanged.emit()
        reply_text = self._turn_reply_buf.strip()
        self._turn_reply_buf = ""
        self.turnFinished.emit(int(exit_code), bool(self._quota_in_turn))
        if int(exit_code) == 0 and reply_text:
            self.replyReady.emit(reply_text)

    def _on_proc_error(self, _error) -> None:
        if self._busy:
            self._busy = False
            self._active_task_label = "Error"
            self.append_output(f"\n[ERROR PROCESO] {self._proc.errorString()}\n")
            self.stateChanged.emit()
