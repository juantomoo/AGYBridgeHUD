"""Shared CLI helpers for AGY CLI and Antigravity 2.0 discovery."""

from __future__ import annotations

import re
import shutil
import subprocess
import threading
from pathlib import Path


ANSI_RE = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")
USAGE_PCT_RE = re.compile(r"(\d+)\s*%")
EMAIL_RE = re.compile(r"Signed in as\s+([^\s(]+)", re.IGNORECASE)
QUOTA_ERROR_RE = re.compile(
    r"resource_exhausted|individual quota reached|quota reached|quota exceeded|quota exhausted|code 429",
    re.IGNORECASE,
)
RESET_IN_RE = re.compile(r"Resets in\s+([0-9dhms\s]+)", re.IGNORECASE)
MODEL_EFFORT_RE = re.compile(r"^(.+)-(none|low|medium|high|xhigh|max)$")

AG_DIR = Path.home() / ".gemini" / "antigravity"
BRAIN_DIR = AG_DIR / "brain"


def find_agy_bin() -> str:
    return shutil.which("agy") or str(Path.home() / ".local" / "bin" / "agy")


def find_antigravity_bin() -> str:
    return shutil.which("antigravity2") or shutil.which("antigravity") or "/usr/local/bin/antigravity2"


def find_konsole_bin() -> str:
    return shutil.which("konsole") or "konsole"


def strip_ansi(text: str) -> str:
    return ANSI_RE.sub("", text or "")


def run_bg(fn) -> None:
    threading.Thread(target=fn, daemon=True).start()


def exec_agy(args: list[str], timeout: float = 15.0) -> tuple[int, str, str]:
    agy_bin = find_agy_bin()
    try:
        res = subprocess.run(
            [agy_bin, *args],
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
        return res.returncode, res.stdout or "", res.stderr or ""
    except FileNotFoundError:
        return 127, "", "No se encontró el binario agy"
    except subprocess.TimeoutExpired:
        return 124, "", "Tiempo de espera agotado"
    except Exception as exc:
        return 1, "", str(exc)


def dlog(debug_bus, level: str, source: str, message: str) -> None:
    if debug_bus is not None:
        debug_bus.log(level, source, message)
