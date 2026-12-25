"""Unified QML facade combining AgyAuthManager, AgyTelemetry, and AgyRunner."""

from __future__ import annotations

import subprocess
from pathlib import Path

from PyQt6.QtCore import QObject, QTimer, pyqtProperty, pyqtSignal, pyqtSlot

from backend.agy_auth import AgyAuthManager
from backend.agy_cli import dlog, find_agy_bin, find_antigravity_bin, find_konsole_bin
from backend.agy_runner import AgyRunner
from backend.agy_telemetry import AgyTelemetry


class AgyBridge(QObject):
    """Single clean QObject surface exposed to QML and CLI IPC."""

    telemetryChanged = pyqtSignal()
    modelsChanged = pyqtSignal()
    agentsChanged = pyqtSignal()
    mcpChanged = pyqtSignal()
    pluginsChanged = pyqtSignal()
    conversationsChanged = pyqtSignal()
    outputChanged = pyqtSignal()
    stateChanged = pyqtSignal()
    configChanged = pyqtSignal()
    authChanged = pyqtSignal()
    criticalChanged = pyqtSignal()
    replyReady = pyqtSignal(str)
    notice = pyqtSignal(str, str)

    def __init__(self, settings_path: Path, debug_bus=None, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._debug = debug_bus
        self.auth = AgyAuthManager(debug_bus=debug_bus, parent=self)
        self.telemetry = AgyTelemetry(debug_bus=debug_bus, parent=self)
        self.runner = AgyRunner(settings_path, debug_bus=debug_bus, parent=self)

        # Forward domain signals to facade signals
        self.telemetry.telemetryChanged.connect(self.telemetryChanged)
        self.telemetry.modelsChanged.connect(self._on_models_changed)
        self.telemetry.agentsChanged.connect(self.agentsChanged)
        self.telemetry.mcpChanged.connect(self.mcpChanged)
        self.telemetry.pluginsChanged.connect(self.pluginsChanged)
        self.telemetry.conversationsChanged.connect(self.conversationsChanged)
        self.telemetry.quotaZeroDetected.connect(self.auth.trigger_quota_exhausted)
        self.telemetry.notice.connect(self.notice)

        self.auth.statusChanged.connect(self.telemetryChanged)
        self.auth.authStateChanged.connect(self.authChanged)
        self.auth.outputMessage.connect(self.runner.append_output)
        self.auth.notice.connect(self.notice)
        self.auth.switchSucceeded.connect(self._on_auth_switched)

        self.runner.outputChanged.connect(self.outputChanged)
        self.runner.stateChanged.connect(self.stateChanged)
        self.runner.configChanged.connect(self.configChanged)
        self.runner.criticalChanged.connect(self.criticalChanged)
        self.runner.quotaErrorDetected.connect(self.auth.trigger_quota_exhausted)
        self.runner.turnFinished.connect(self._on_turn_finished)
        self.runner.replyReady.connect(self.replyReady)
        self.runner.notice.connect(self.notice)

        self._local_timer = QTimer(self)
        self._local_timer.setInterval(4000)
        self._local_timer.timeout.connect(self.telemetry.refresh_local_state)
        self._local_timer.start()

        self._usage_timer = QTimer(self)
        self._usage_timer.setInterval(300000)
        self._usage_timer.timeout.connect(self.refreshUsage)
        self._usage_timer.start()

        self.telemetry.refresh_local_state()
        QTimer.singleShot(250, self.refreshAll)

    @pyqtSlot(bool)
    def setVisible(self, visible: bool) -> None:
        self._local_timer.setInterval(4000 if visible else 15000)

    def _on_models_changed(self) -> None:
        self.runner.reconcile_model(self.telemetry.models)
        self.modelsChanged.emit()

    def _on_auth_switched(self, _email: str) -> None:
        self.runner.new_session()
        self.telemetry.refresh_usage()
        self.telemetry.refresh_models()

    def _on_turn_finished(self, exit_code: int, quota_triggered: bool) -> None:
        if exit_code == 0 and not quota_triggered:
            self.auth.clear_quota_on_success()
        self.auth.reset_turn_flag()
        QTimer.singleShot(800, self.refreshUsage)
        QTimer.singleShot(1200, self.refreshConversations)

    def shutdown(self) -> None:
        self.runner.shutdown()

    # ---------- Telemetry & Auth Properties ----------
    @pyqtProperty(int, notify=telemetryChanged)
    def usagePercent(self) -> int:
        return self.telemetry.usagePercent

    @pyqtProperty(str, notify=telemetryChanged)
    def usageLabel(self) -> str:
        return self.telemetry.usageLabel

    @pyqtProperty(str, notify=telemetryChanged)
    def usageReset(self) -> str:
        return self.telemetry.usageReset

    @pyqtProperty(str, notify=telemetryChanged)
    def accountEmail(self) -> str:
        return self.auth.accountEmail

    @pyqtProperty(bool, notify=telemetryChanged)
    def signedIn(self) -> bool:
        return self.auth.signedIn

    @pyqtProperty(bool, notify=authChanged)
    def authBusy(self) -> bool:
        return self.auth.authBusy

    @pyqtProperty(bool, notify=authChanged)
    def quotaExhausted(self) -> bool:
        return self.auth.quotaExhausted

    @pyqtProperty(str, notify=authChanged)
    def quotaMessage(self) -> str:
        return self.auth.quotaMessage

    @pyqtProperty(str, notify=telemetryChanged)
    def remoteStatus(self) -> str:
        return self.telemetry.remoteStatus

    @pyqtProperty(str, notify=telemetryChanged)
    def remoteDetail(self) -> str:
        return self.telemetry.remoteDetail

    @pyqtProperty(str, notify=telemetryChanged)
    def serverStatus(self) -> str:
        return self.telemetry.serverStatus

    @pyqtProperty(str, notify=telemetryChanged)
    def serverDetail(self) -> str:
        return self.telemetry.serverDetail

    @pyqtProperty(bool, notify=telemetryChanged)
    def antigravityRunning(self) -> bool:
        return self.telemetry.antigravityRunning

    @pyqtProperty(int, notify=telemetryChanged)
    def localConvCount(self) -> int:
        return self.telemetry.localConvCount

    @pyqtProperty(str, notify=telemetryChanged)
    def agyVersion(self) -> str:
        return self.telemetry.agyVersion

    @pyqtProperty("QVariantList", notify=modelsChanged)
    def models(self) -> list[dict]:
        return self.telemetry.models

    @pyqtProperty("QVariantList", notify=agentsChanged)
    def agents(self) -> list[str]:
        return self.telemetry.agents

    @pyqtProperty("QVariantList", notify=mcpChanged)
    def mcpServers(self) -> list[dict]:
        return self.telemetry.mcpServers

    @pyqtProperty(int, notify=mcpChanged)
    def mcpEnabledCount(self) -> int:
        return sum(1 for m in self.telemetry.mcpServers if m.get("enabled"))

    @pyqtProperty("QVariantList", notify=pluginsChanged)
    def plugins(self) -> list[dict]:
        return self.telemetry.plugins

    @pyqtProperty(int, notify=pluginsChanged)
    def pluginsEnabledCount(self) -> int:
        return sum(1 for p in self.telemetry.plugins if p.get("enabled"))

    @pyqtProperty("QVariantList", notify=conversationsChanged)
    def conversations(self) -> list[dict]:
        return self.telemetry.conversations

    @pyqtProperty(str, notify=conversationsChanged)
    def conversationsSummary(self) -> str:
        return self.telemetry.conversationsSummary

    # ---------- Runner Properties ----------
    @pyqtProperty(str, notify=configChanged)
    def activeModel(self) -> str:
        return self.runner.activeModel

    @pyqtProperty(str, notify=configChanged)
    def activeEffort(self) -> str:
        return self.runner.activeEffort

    @pyqtProperty(str, notify=configChanged)
    def activeMode(self) -> str:
        return self.runner.activeMode

    @pyqtProperty(str, notify=configChanged)
    def permissionMode(self) -> str:
        return self.runner.permissionMode

    @pyqtProperty(bool, notify=configChanged)
    def autoApprove(self) -> bool:
        return self.runner.permissionMode == "auto"

    @pyqtProperty(bool, notify=configChanged)
    def alwaysOnTop(self) -> bool:
        return self.runner.alwaysOnTop

    @pyqtProperty(bool, notify=configChanged)
    def resumeEnabled(self) -> bool:
        return self.runner.resumeEnabled

    @pyqtProperty(str, notify=configChanged)
    def activeAgent(self) -> str:
        return self.runner.activeAgent

    @pyqtProperty(str, notify=configChanged)
    def activeProject(self) -> str:
        return self.runner.activeProject

    @pyqtProperty(str, notify=configChanged)
    def activeWorkspace(self) -> str:
        return self.runner.activeWorkspace

    @pyqtProperty("QVariantList", notify=configChanged)
    def workspaces(self) -> list[str]:
        return self.runner.workspaces

    @pyqtProperty(bool, notify=stateChanged)
    def busy(self) -> bool:
        return self.runner.busy

    @pyqtProperty(str, notify=stateChanged)
    def activeTaskLabel(self) -> str:
        return self.runner.activeTaskLabel

    @pyqtProperty(str, notify=outputChanged)
    def outputLog(self) -> str:
        return self.runner.outputLog

    @pyqtProperty(str, notify=stateChanged)
    def lastConversationId(self) -> str:
        return self.runner.lastConversationId

    @pyqtProperty(bool, notify=criticalChanged)
    def criticalPending(self) -> bool:
        return self.runner.criticalPending

    @pyqtProperty(str, notify=criticalChanged)
    def criticalReason(self) -> str:
        return self.runner.criticalReason

    @pyqtProperty(str, notify=criticalChanged)
    def criticalPromptPreview(self) -> str:
        return self.runner.criticalPromptPreview

    # ---------- Config Slots ----------
    @pyqtSlot(str)
    def setModel(self, model_id: str) -> None:
        self.runner.set_model(model_id)

    @pyqtSlot(str)
    def setEffort(self, effort: str) -> None:
        self.runner.set_effort(effort, self.telemetry.models)

    @pyqtSlot(str)
    def setMode(self, mode: str) -> None:
        self.runner.set_mode(mode)

    @pyqtSlot(str)
    def setPermissionMode(self, perm: str) -> None:
        self.runner.set_permission_mode(perm)

    @pyqtSlot(bool)
    def setAutoApprove(self, enabled: bool) -> None:
        self.runner.set_permission_mode("auto" if enabled else "safe")

    @pyqtSlot(bool)
    def setAlwaysOnTop(self, enabled: bool) -> None:
        self.runner.set_always_on_top(enabled)

    @pyqtSlot(bool)
    def setResumeEnabled(self, enabled: bool) -> None:
        self.runner.set_resume_enabled(enabled)

    @pyqtSlot(str)
    def setAgent(self, agent_name: str) -> None:
        self.runner.set_agent(agent_name)

    @pyqtSlot(str)
    def setProject(self, project_name: str) -> None:
        self.runner.set_project(project_name)

    @pyqtSlot(str)
    def setWorkspace(self, path: str) -> None:
        self.runner.set_workspace(path)

    # ---------- Refresh & Control Slots ----------
    @pyqtSlot()
    def refreshAll(self) -> None:
        self.telemetry.refresh_version()
        self.auth.refresh()
        self.telemetry.refresh_usage()
        self.telemetry.refresh_mcp()
        self.telemetry.refresh_plugins()
        self.telemetry.refresh_models()
        self.telemetry.refresh_agents()
        self.telemetry.refresh_conversations()
        self.telemetry.refresh_remote_status()
        self.telemetry.refresh_server_status()

    @pyqtSlot()
    def refreshAuthStatus(self) -> None:
        self.auth.refresh()

    @pyqtSlot()
    def switchAccount(self) -> None:
        if self.runner.busy:
            self.runner.kill_active()
        self.auth.switch_account()

    @pyqtSlot()
    def loginAccount(self) -> None:
        self.auth.login_account()

    @pyqtSlot()
    def logoutAccount(self) -> None:
        if self.runner.busy:
            self.runner.kill_active()
        self.runner.new_session()
        self.auth.logout_account()

    @pyqtSlot()
    def dismissQuotaAlert(self) -> None:
        self.auth.dismiss_quota_alert()

    @pyqtSlot()
    def refreshUsage(self) -> None:
        self.telemetry.refresh_usage()

    @pyqtSlot()
    def refreshMcp(self) -> None:
        self.telemetry.refresh_mcp()

    @pyqtSlot(str, bool)
    def toggleMcp(self, name: str, enable: bool) -> None:
        self.telemetry.toggle_mcp(name, enable)

    @pyqtSlot()
    def refreshPlugins(self) -> None:
        self.telemetry.refresh_plugins()

    @pyqtSlot(str, bool)
    def togglePlugin(self, name: str, enable: bool) -> None:
        self.telemetry.toggle_plugin(name, enable)

    @pyqtSlot()
    def refreshConversations(self) -> None:
        self.telemetry.refresh_conversations()

    @pyqtSlot()
    def compactConversations(self) -> None:
        self.telemetry.compact_conversations()

    @pyqtSlot(str)
    def cleanConversation(self, conv_id: str) -> None:
        self.telemetry.clean_conversation(conv_id)

    @pyqtSlot(str)
    def openConversation(self, conv_id: str) -> None:
        self.runner.open_conversation(conv_id)

    @pyqtSlot()
    def refreshRemoteStatus(self) -> None:
        self.telemetry.refresh_remote_status()

    @pyqtSlot(str)
    def remoteControlAction(self, action: str) -> None:
        self.telemetry.remote_control_action(action)

    @pyqtSlot()
    def refreshServerStatus(self) -> None:
        self.telemetry.refresh_server_status()

    @pyqtSlot(str)
    def serverAction(self, action: str) -> None:
        self.telemetry.server_action(action)

    # ---------- Execution Slots ----------
    @pyqtSlot(str)
    def sendPrompt(self, prompt: str) -> None:
        self.auth.reset_turn_flag()
        self.runner.send_prompt(prompt)

    @pyqtSlot(str, bool)
    def sendPromptForced(self, prompt: str, force: bool) -> None:
        self.auth.reset_turn_flag()
        self.runner.send_prompt(prompt, force=force)

    @pyqtSlot()
    def confirmCriticalPrompt(self) -> None:
        self.runner.confirm_critical_prompt()

    @pyqtSlot()
    def cancelCriticalPrompt(self) -> None:
        self.runner.cancel_critical_prompt()

    @pyqtSlot()
    def newSession(self) -> None:
        self.runner.new_session()

    @pyqtSlot()
    def clearOutput(self) -> None:
        self.runner.clear_output()

    @pyqtSlot()
    def killActiveTask(self) -> None:
        self.runner.kill_active()

    @pyqtSlot(str)
    def runQuickAction(self, action_id: str) -> None:
        prompts = {
            "repo_status": (
                "Revisa brevemente el estado actual de este proyecto (git status, archivos principales y próximos pasos). "
                "Responde en español, en máximo 8 líneas claras."
            ),
            "system_health": (
                "Revisa rápidamente la salud actual del sistema Linux (disco, memoria, procesos con más carga, servicios con fallo). "
                "Responde en español en viñetas concisas."
            ),
            "plan_next": (
                "Propón un plan mínimo y ejecutable de 3 pasos para avanzar hoy en este proyecto sin sobre-ingeniería. "
                "Responde en español."
            ),
        }
        if action_id in prompts:
            self.sendPrompt(prompts[action_id])
        elif action_id == "refresh_all":
            self.refreshAll()
            self.notice.emit("ok", "Sincronizando telemetría AGY...")
        elif action_id == "launch_ag":
            self.launchAntigravity()
        elif action_id == "launch_agy_tui":
            self.openAgyTerminal()
        elif action_id == "launch_agy_hub":
            self.openAgyHub()
        elif action_id == "launch_agentview":
            self.openAgentView()

    # ---------- External launchers ----------
    @pyqtSlot()
    def launchAntigravity(self) -> None:
        try:
            subprocess.Popen(
                [find_antigravity_bin()],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            self.notice.emit("ok", "Lanzando Antigravity 2.0...")
            QTimer.singleShot(1500, self.telemetry.refresh_local_state)
        except Exception as exc:
            self.notice.emit("error", f"No se pudo abrir Antigravity 2.0: {exc}")

    @pyqtSlot()
    def openAgyTerminal(self) -> None:
        try:
            subprocess.Popen(
                [find_konsole_bin(), "--workdir", self.runner.activeWorkspace, "-e", find_agy_bin()],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            self.notice.emit("ok", "Abriendo sesión AGY en Konsole")
        except Exception as exc:
            self.notice.emit("error", f"Error abriendo Konsole: {exc}")

    @pyqtSlot()
    def openAgentView(self) -> None:
        try:
            subprocess.Popen(
                [find_konsole_bin(), "--workdir", self.runner.activeWorkspace, "-e", find_agy_bin(), "agentview"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            self.notice.emit("ok", "Abriendo AGY Agent View")
        except Exception as exc:
            self.notice.emit("error", f"Error abriendo Agent View: {exc}")

    @pyqtSlot()
    def openAgyHub(self) -> None:
        try:
            subprocess.Popen(
                [find_konsole_bin(), "-e", find_agy_bin(), "--hub", "--hub-port", "4400"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            self.notice.emit("ok", "Lanzando AGY Hub Web en http://127.0.0.1:4400")
            dlog(self._debug, "INFO", "HUB", "Iniciando agy --hub --hub-port 4400")
        except Exception as exc:
            self.notice.emit("error", f"Error lanzando AGY Hub: {exc}")
