"""Cached system icon provider for QML (`image://sysicon/<icon-name-or-path>`)."""

from __future__ import annotations

import configparser
import os
import threading
from pathlib import Path
from urllib.parse import unquote

from PyQt6.QtCore import QSize, Qt
from PyQt6.QtGui import QColor, QIcon, QPainter, QPixmap
from PyQt6.QtQuick import QQuickImageProvider


class SystemIconProvider(QQuickImageProvider):
    """Resolves freedesktop theme icons (GothZen -> breeze-dark -> breeze) and file paths."""

    def __init__(self) -> None:
        super().__init__(QQuickImageProvider.ImageType.Pixmap)
        self._cache: dict[str, QPixmap] = {}
        self._lock = threading.Lock()
        self._ensure_icon_theme()
        self._fallback = self._make_fallback()

    @staticmethod
    def _ensure_icon_theme() -> None:
        search = list(QIcon.themeSearchPaths())
        for path in (
            str(Path.home() / ".local" / "share" / "icons"),
            "/var/lib/flatpak/exports/share/icons",
            "/usr/share/icons",
            str(Path.home() / ".icons"),
        ):
            if os.path.isdir(path) and path not in search:
                search.insert(0, path)
        QIcon.setThemeSearchPaths(search)

        if QIcon.themeName():
            return
        kdeglobals = Path.home() / ".config" / "kdeglobals"
        if kdeglobals.is_file():
            cp = configparser.ConfigParser(interpolation=None, strict=False)
            try:
                cp.read(kdeglobals, encoding="utf-8")
                theme = cp.get("Icons", "Theme", fallback="").strip()
                if theme:
                    QIcon.setThemeName(theme)
                    if not QIcon.fallbackThemeName():
                        QIcon.setFallbackThemeName("breeze-dark")
                    return
            except Exception:
                pass
        QIcon.setThemeName("GothZen")
        if not QIcon.fallbackThemeName():
            QIcon.setFallbackThemeName("breeze-dark")

    @staticmethod
    def _make_fallback() -> QPixmap:
        px = QPixmap(64, 64)
        px.fill(Qt.GlobalColor.transparent)
        p = QPainter(px)
        p.setRenderHint(QPainter.RenderHint.Antialiasing)
        p.setPen(QColor("#64B496"))
        p.setBrush(QColor(21, 33, 29, 180))
        p.drawRect(8, 8, 48, 48)
        p.drawLine(20, 24, 44, 24)
        p.drawLine(20, 32, 44, 32)
        p.drawLine(20, 40, 34, 40)
        p.end()
        return px

    def clear_cache(self) -> None:
        with self._lock:
            self._cache.clear()

    def requestPixmap(self, icon_id: str, requested_size: QSize) -> tuple[QPixmap, QSize]:  # type: ignore[override]
        key_raw = unquote(icon_id or "").strip()
        w = requested_size.width() if requested_size.width() > 0 else 64
        h = requested_size.height() if requested_size.height() > 0 else 64
        target = max(16, min(128, max(w, h)))
        cache_key = f"{key_raw}@{target}"

        with self._lock:
            cached = self._cache.get(cache_key)
            if cached is not None:
                return cached, cached.size()

        px = QPixmap()
        if key_raw:
            if os.path.isfile(key_raw):
                px = QPixmap(key_raw)
            else:
                icon = QIcon.fromTheme(key_raw)
                if icon.isNull() and "." in key_raw:
                    icon = QIcon.fromTheme(key_raw.split(".")[-1].lower())
                if icon.isNull():
                    icon = QIcon.fromTheme("application-x-executable")
                if not icon.isNull():
                    px = icon.pixmap(QSize(target, target))

        if px.isNull():
            px = self._fallback.scaled(target, target, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation)
        elif px.width() != target or px.height() != target:
            px = px.scaled(target, target, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation)

        with self._lock:
            if len(self._cache) > 512:
                self._cache.clear()
            self._cache[cache_key] = px

        return px, px.size()
