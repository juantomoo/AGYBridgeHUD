"""Structured live debug event bus with ring buffer, QML error counter, and rotating log file."""

from __future__ import annotations

import json
import threading
import time
from collections import deque
from pathlib import Path

from PyQt6.QtCore import QObject, pyqtProperty, pyqtSignal, pyqtSlot


class DebugBus(QObject):
    """Thread-safe event log exposed to QML and CLI IPC."""

    entriesChanged = pyqtSignal()
    filterChanged = pyqtSignal()
    _appendRequested = pyqtSignal(str, str, str)  # (level, source, message)

    MAX_ENTRIES = 400
    MAX_LOG_BYTES = 1024 * 1024

    def __init__(self, log_path: Path, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._log_path = log_path
        self._log_path.parent.mkdir(parents=True, exist_ok=True)
        self._lock = threading.Lock()
        self._entries: deque[dict] = deque(maxlen=self.MAX_ENTRIES)
        self._seq = 0
        self._error_count = 0
        self._qml_error_count = 0
        self._filter_level = "ALL"
        self._filter_text = ""

        # Write a clear session header so restarts are easy to distinguish in bridge.log.
        self._write_raw(f"\n===== SESIÓN {time.strftime('%Y-%m-%d %H:%M:%S')} =====\n")

        # Queued signal ensures any thread can log safely into the Qt UI thread.
        self._appendRequested.connect(self._append_on_main)
        self.log("INFO", "BOOT", f"DebugBus activo -> {self._log_path}")

    @pyqtProperty("QVariantList", notify=entriesChanged)
    def entries(self) -> list[dict]:
        lvl = self._filter_level
        needle = self._filter_text.lower().strip()
        with self._lock:
            items = list(self._entries)
        out: list[dict] = []
        for item in items:
            if lvl != "ALL" and item["level"] != lvl:
                continue
            if needle and needle not in item["message"].lower() and needle not in item["source"].lower():
                continue
            out.append(item)
        return out

    @pyqtProperty(int, notify=entriesChanged)
    def entryCount(self) -> int:
        with self._lock:
            return len(self._entries)

    @pyqtProperty(int, notify=entriesChanged)
    def errorCount(self) -> int:
        return self._error_count

    @pyqtProperty(int, notify=entriesChanged)
    def qmlErrorCount(self) -> int:
        return self._qml_error_count

    @pyqtProperty(str, notify=filterChanged)
    def filterLevel(self) -> str:
        return self._filter_level

    @pyqtProperty(str, notify=filterChanged)
    def filterText(self) -> str:
        return self._filter_text

    @pyqtProperty(str, constant=True)
    def logPath(self) -> str:
        return str(self._log_path)

    def log(self, level: str, source: str, message: str) -> None:
        clean_level = (level or "INFO").upper()[:8]
        clean_source = (source or "APP").upper()[:12]
        clean_msg = str(message).strip().replace("\r", "")
        if not clean_msg:
            return
        if len(clean_msg) > 600:
            clean_msg = clean_msg[:597] + "..."
        try:
            self._appendRequested.emit(clean_level, clean_source, clean_msg)
        except RuntimeError:
            pass

    @pyqtSlot(str, str, str)
    def _append_on_main(self, level: str, source: str, message: str) -> None:
        ts = time.strftime("%H:%M:%S")
        full_ts = time.strftime("%Y-%m-%d %H:%M:%S")
        with self._lock:
            self._seq += 1
            entry = {
                "seq": self._seq,
                "ts": ts,
                "level": level,
                "source": source,
                "message": message,
            }
            self._entries.append(entry)
            if level == "ERROR":
                self._error_count += 1
            if level == "QML" or (source == "QT" and level == "ERROR"):
                self._qml_error_count += 1
        self._write_raw(f"{full_ts} [{level:<5}] [{source:<10}] #{entry['seq']} {message}\n")
        self.entriesChanged.emit()

    def _write_raw(self, line: str) -> None:
        try:
            if self._log_path.exists() and self._log_path.stat().st_size >= self.MAX_LOG_BYTES:
                backup = self._log_path.with_suffix(".log.1")
                if backup.exists():
                    backup.unlink()
                self._log_path.rename(backup)
            with self._log_path.open("a", encoding="utf-8") as fh:
                fh.write(line)
        except OSError:
            pass

    @pyqtSlot(str)
    def setFilterLevel(self, level: str) -> None:
        val = (level or "ALL").upper()
        if val != self._filter_level:
            self._filter_level = val
            self.filterChanged.emit()
            self.entriesChanged.emit()

    @pyqtSlot(str)
    def setFilterText(self, text: str) -> None:
        val = text or ""
        if val != self._filter_text:
            self._filter_text = val
            self.filterChanged.emit()
            self.entriesChanged.emit()

    @pyqtSlot()
    def clear(self) -> None:
        with self._lock:
            self._entries.clear()
            self._error_count = 0
            self._qml_error_count = 0
        self.entriesChanged.emit()
        self.log("INFO", "DEBUG", "Buffer de debug reiniciado")

    @pyqtSlot(result=str)
    def dumpText(self) -> str:
        lines = []
        for e in self.entries:
            lines.append(f"{e['ts']} [{e['level']}] [{e['source']}] {e['message']}")
        return "\n".join(lines)

    def recent(self, limit: int = 50, level: str = "ALL", since_seq: int = 0) -> list[dict]:
        lvl = (level or "ALL").upper()
        with self._lock:
            items = list(self._entries)
        filtered = [
            e for e in items
            if e["seq"] > since_seq and (lvl == "ALL" or e["level"] == lvl)
        ]
        return filtered[-max(1, min(limit, self.MAX_ENTRIES)):]

    def export_json(self, limit: int = 50, level: str = "ALL", since_seq: int = 0) -> str:
        return json.dumps(self.recent(limit=limit, level=level, since_seq=since_seq), ensure_ascii=False)
