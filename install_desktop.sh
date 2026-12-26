#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DESKTOP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
DESKTOP_FILE="$DESKTOP_DIR/agy-bridge-hud.desktop"

mkdir -p "$DESKTOP_DIR"
chmod +x "$PROJECT_DIR/run.sh" "$PROJECT_DIR/main.py"

cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Name=AGY Bridge HUD
GenericName=Puente de Mando IA
Comment=Panel sci-fi GothZen en Qt/QML para controlar Antigravity 2.0, AGY CLI, voz Xisqua, apps, multimedia y telemetría del PC
Exec="$PROJECT_DIR/run.sh" --toggle
Icon=utilities-system-monitor
Terminal=false
Type=Application
Categories=System;Monitor;
StartupWMClass=agy-bridge-hud
Keywords=antigravity;agy;hud;dashboard;monitor;media;xisqua;voice;launcher;gothzen;
EOF

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$DESKTOP_DIR" >/dev/null 2>&1 || true
fi

echo "Instalado: $DESKTOP_FILE"
echo "Sugerencia KDE Wayland: Preferencias del Sistema -> Atajos -> Añadir comando -> $PROJECT_DIR/run.sh --toggle (ej. Meta+F12)"
