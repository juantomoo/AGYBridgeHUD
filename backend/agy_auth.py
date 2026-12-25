"""Official AGY CLI authentication and quota-exhaustion manager."""

from __future__ import annotations

import subprocess

from PyQt6.QtCore import QObject, QTimer, pyqtSignal, pyqtSlot

from backend.agy_cli import (
    EMAIL_RE,
    RESET_IN_RE,
    dlog,
    exec_agy,
    find_agy_bin,
    find_konsole_bin,
    run_bg,
    strip_ansi,
)


class AgyAuthManager(QObject):
    """Handles `agy login --status`, `agy logout`, `agy login`, and quota-exhausted prompts."""

    statusChanged = pyqtSignal()
    authStateChanged = pyqtSignal()
    switchSucceeded = pyqtSignal(str)
    outputMessage = pyqtSignal(str)
    notice = pyqtSignal(str, str)
    _checked = pyqtSignal(bool, str)

    def __init__(self, debug_bus=None, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._debug = debug_bus
        self._account_email: str = "Consultando..."
        self._signed_in: bool = False
        self._auth_busy: bool = False
        self._auth_switching: bool = False
        self._auth_saw_signed_out: bool = False
        self._auth_prev_email: str = ""
        self._auth_poll_attempts: int = 0
        self._auth_proc: subprocess.Popen | None = None
        self._quota_exhausted: bool = False
        self._quota_message: str = ""
        self._quota_notified_in_turn: bool = False

        self._checked.connect(self._on_checked)
        self._poll_timer = QTimer(self)
        self._poll_timer.setInterval(3000)
        self._poll_timer.timeout.connect(self._poll_step)

    @property
    def accountEmail(self) -> str:
        return self._account_email

    @property
    def signedIn(self) -> bool:
        return self._signed_in

    @property
    def authBusy(self) -> bool:
        return self._auth_busy

    @property
    def quotaExhausted(self) -> bool:
        return self._quota_exhausted

    @property
    def quotaMessage(self) -> str:
        return self._quota_message

    def reset_turn_flag(self) -> None:
        self._quota_notified_in_turn = False

    def clear_quota_on_success(self) -> None:
        if self._quota_exhausted:
            self._quota_exhausted = False
            self._quota_message = ""
            self.authStateChanged.emit()

    def refresh(self) -> None:
        def worker() -> None:
            rc, out, err = exec_agy(["login", "--status"], timeout=8.0)
            combined = strip_ansi(out + "\n" + err).strip()
            match = EMAIL_RE.search(combined)
            signed_in = (rc == 0) and ("not signed in" not in combined.lower())
            email = (match.group(1) if match else "Sesión activa") if signed_in else "Sin sesión"
            if rc not in (0, 1):
                dlog(self._debug, "WARN", "AUTH", f"login --status rc={rc}: {combined[:160]}")
            self._checked.emit(signed_in, email)

        run_bg(worker)

    def refresh_sync(self) -> tuple[bool, str]:
        """Synchronous check for CLI `ctl agy-auth status` callers."""
        rc, out, err = exec_agy(["login", "--status"], timeout=8.0)
        combined = strip_ansi(out + "\n" + err).strip()
        match = EMAIL_RE.search(combined)
        signed_in = (rc == 0) and ("not signed in" not in combined.lower())
        email = (match.group(1) if match else "Sesión activa") if signed_in else "Sin sesión"
        self._on_checked(signed_in, email)
        return signed_in, email

    @pyqtSlot(bool, str)
    def _on_checked(self, signed_in: bool, email: str) -> None:
        changed = (signed_in != self._signed_in) or (email != self._account_email)
        self._signed_in = signed_in
        self._account_email = email
        if changed:
            self.statusChanged.emit()

        if not self._auth_switching:
            return

        if not signed_in:
            self._auth_saw_signed_out = True

        proc_done = self._auth_proc is not None and self._auth_proc.poll() is not None
        switched = signed_in and (
            self._auth_saw_signed_out
            or (self._auth_prev_email not in ("", "Consultando...", "Sin sesión") and email != self._auth_prev_email)
        )

        if switched:
            self._finish_switch(True, f"Cuenta activa: {email}")
        elif proc_done:
            if signed_in:
                self._finish_switch(True, f"Sesión activa: {email}")
            else:
                self._finish_switch(False, "Sesión cerrada. Usa Entrar para iniciar con tu cuenta de respaldo.")

    def _poll_step(self) -> None:
        self._auth_poll_attempts += 1
        if self._auth_poll_attempts > 60:
            self._finish_switch(False, "Tiempo de espera de autenticación agotado. Pulsa Actualizar si ya entraste.")
            return
        self.refresh()

    def _finish_switch(self, ok: bool, message: str) -> None:
        self._poll_timer.stop()
        self._auth_switching = False
        self._auth_busy = False
        self._auth_proc = None
        if ok:
            self._quota_exhausted = False
            self._quota_message = ""
            self.outputMessage.emit(f"\n[AUTH] {message}\n")
            self.notice.emit("ok", message)
            dlog(self._debug, "OK", "AUTH", message)
            self.switchSucceeded.emit(self._account_email)
        else:
            self.outputMessage.emit(f"\n[AUTH] {message}\n")
            self.notice.emit("warn", message)
            dlog(self._debug, "WARN", "AUTH", message)
        self.authStateChanged.emit()

    def trigger_quota_exhausted(self, raw_msg: str) -> None:
        clean = strip_ansi(str(raw_msg or "")).strip()
        reset_m = RESET_IN_RE.search(clean)
        reset_part = f"Se reinicia en {reset_m.group(1).strip()}." if reset_m else ""
        short = f"Cuota individual agotada. {reset_part}".strip()
        changed = (not self._quota_exhausted) or (short != self._quota_message)
        self._quota_exhausted = True
        self._quota_message = short
        if not self._quota_notified_in_turn:
            self._quota_notified_in_turn = True
            self.outputMessage.emit(
                "\n[CUOTA AGOTADA] Usa «Cambiar a cuenta de respaldo» para cerrar sesión e iniciar con otra cuenta.\n"
            )
            dlog(self._debug, "ERROR", "QUOTA", short)
            self.notice.emit("error", "Cuota agotada — puedes cambiar a tu cuenta de respaldo")
        if changed:
            self.authStateChanged.emit()

    def dismiss_quota_alert(self) -> None:
        if self._quota_exhausted:
            self._quota_exhausted = False
            self._quota_message = ""
            self.authStateChanged.emit()

    def switch_account(self) -> None:
        if self._auth_busy:
            self.notice.emit("warn", "Ya hay un cambio de cuenta en curso.")
            return
        agy_bin = find_agy_bin()
        self._launch_terminal(
            f'echo "=== AGY Bridge HUD: Cambio de cuenta ==="; '
            f'"{agy_bin}" logout || true; '
            f'echo ""; echo "Inicia sesión con tu cuenta de respaldo en el navegador (o usa la URL mostrada):"; '
            f'"{agy_bin}" login; ec=$?; echo ""; echo "Estado: exit $ec"; '
            f'read -r -p "Presiona Enter para cerrar..."',
            "Cerrando sesión y abriendo inicio de sesión de respaldo...",
        )

    def login_account(self) -> None:
        if self._auth_busy:
            self.notice.emit("warn", "Ya hay un inicio de sesión en curso.")
            return
        agy_bin = find_agy_bin()
        self._launch_terminal(
            f'echo "=== AGY Bridge HUD: Iniciar sesión ==="; '
            f'"{agy_bin}" login; ec=$?; echo ""; echo "Estado: exit $ec"; '
            f'read -r -p "Presiona Enter para cerrar..."',
            "Abriendo inicio de sesión AGY en Konsole...",
        )

    def logout_account(self) -> None:
        if self._auth_busy:
            return
        self._auth_busy = True
        self.authStateChanged.emit()

        def worker() -> None:
            rc, out, err = exec_agy(["logout"], timeout=15.0)
            msg = ((out or err).strip().splitlines() or ["Sesión cerrada"])[0]
            if rc == 0:
                dlog(self._debug, "OK", "AUTH", "Sesión cerrada (agy logout)")
                self.notice.emit("ok", "Sesión cerrada. Usa Entrar para tu cuenta de respaldo.")
            else:
                dlog(self._debug, "ERROR", "AUTH", f"agy logout falló: {msg}")
                self.notice.emit("error", f"Logout: {msg[:64]}")
            self._auth_busy = False
            self.authStateChanged.emit()
            self.refresh()

        run_bg(worker)

    def _launch_terminal(self, shell_cmd: str, start_msg: str) -> None:
        self._auth_prev_email = self._account_email
        self._auth_saw_signed_out = False
        self._auth_poll_attempts = 0
        self._auth_switching = True
        self._auth_busy = True
        self.authStateChanged.emit()
        dlog(self._debug, "INFO", "AUTH", start_msg)
        self.outputMessage.emit(f"\n[AUTH] {start_msg}\n")
        try:
            self._auth_proc = subprocess.Popen(
                [find_konsole_bin(), "-e", "bash", "-c", shell_cmd],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            self.notice.emit("ok", start_msg)
            self._poll_timer.start()
        except Exception as exc:
            self._auth_busy = False
            self._auth_switching = False
            self.authStateChanged.emit()
            dlog(self._debug, "ERROR", "AUTH", f"No se pudo abrir Konsole para auth: {exc}")
            self.notice.emit("error", f"Error abriendo Konsole: {exc}")
