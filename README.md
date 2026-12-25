# AGY Bridge HUD — Puente de Mando (Qt/QML)

Panel de control autónomo e **independiente** en **PyQt6 + QML** para Linux / KDE Plasma (Wayland). Integra **`agy` CLI**, **Antigravity 2.0**, telemetría del equipo, multimedia MPRIS/PipeWire, control nativo del PC (`nmcli`, `bluetoothctl`, PowerDevil `qdbus-qt6`, `wl-copy`/`wl-paste`, `notify-send`) y debug en vivo por UI y CLI.

## Vistas (`Ctrl+1` a `Ctrl+6`)

1. **Puente (`Ctrl+1`):** Telemetría (`CPU`, `RAM`, `DISCO`, `BATERÍA`, temperaturas `hwmon`), núcleo IA (cuota real, cuenta activa, `srv`/`rem`, botón `Cuenta`/`Respaldo`), acciones rápidas (`Estado Repo`, `Salud PC`, `Plan 3 Pasos`, `AGY Hub :4400`), lanzador configurable (`config/apps.json`), control del PC (Wi-Fi, Bluetooth, brillo con debounce, perfil `ECO/BAL/MAX`), **Modos de Misión** (`config/missions.json`) y barra **Multimedia** (con selector de reproductor MPRIS y rueda de volumen).
2. **Consola (`Ctrl+2`):** Streaming `stream-json`, sincronización modelo ↔ esfuerzo (`low|medium|high|xhigh|max`), selectores de **`--agent`**, **`--project`**, **`--resume`** y modos de permisos **`ADMIN`** (administración sin bloqueos con **Confirmación Crítica** para operaciones destructivas), **`SANDBOX`** (`--sandbox`) y **`SEGURO`** (allowlist de lectura). Incluye detección automática de **cuota agotada** con cambio guiado de cuenta (`agy logout` + `agy login`).
3. **MCP (`Ctrl+3`):** Sub-vistas **`MCP`** (enable/disable), **`PLUGINS`** (`agy plugin list --json` + toggle) y **`CONVERSACIONES`** (`retomar`, `compactar`, `eliminar`), además de **`Servidor AGY Compartido`**, **`Control Remoto`**, **`AGY Hub :4400`**, **`Agent View`** y **`Agentes Registrados`**.
4. **Sistema (`Ctrl+4`):** Históricos en vivo, sensores térmicos, hilos CPU y top procesos (escaneados solo cuando esta pestaña está visible) con confirmación crítica para PIDs ≤ 1000 y daemons esenciales.
5. **Debug (`Ctrl+5`):** `DebugBus` en vivo con filtros, búsqueda, **Hot-Reload QML seguro** (valida sintaxis con `QQmlComponent` antes de reemplazar la ventana), **Auto-Reload**, **Auto-Test** (`qmlErrorCount` separado de errores de runtime) y **Snapshot PNG**.
6. **Voz · Xisqua (`Ctrl+6`):** Asistente de voz offline ultra-ligero (`Vosk` `vosk-model-small-es-0.42` ~39 MB + `pw-record` + gate RMS VAD ≈ 0% CPU en silencio + `espeak-ng` opcional). Se activa con **«Hola Xisqua»** (pronunciado *Shiscua*), reproduce alerta sonora sintetizada, ejecuta acciones locales al instante (apps, volumen, brillo, Wi-Fi, BT, modos, multimedia, estado) y envía investigaciones u órdenes complejas a AGY. Personalizable desde UI o `config/voice.json`.

## Control por CLI (`ctl.py`)

```bash
./run.sh ctl status
./run.sh ctl selftest
./run.sh ctl logs --follow
./run.sh ctl reload
./run.sh ctl snapshot logs/ui.png
./run.sh ctl pin on
./run.sh ctl voice status|on|off|trigger|chime
./run.sh ctl voice say "abre firefox"
./run.sh ctl agy-perm auto|sandbox|safe
./run.sh ctl agy-auth status|switch|login|logout|dismiss
./run.sh ctl agy-server status|start|stop|restart
./run.sh ctl agy-plugins
./run.sh ctl agy-convs
./run.sh ctl agy-hub
./run.sh ctl media cycle|play|pause|vol 60
./run.sh ctl device brightness 75|power balanced|mission enfoque
./run.sh ctl agy [--force] "orden"
```

## Desarrollo y atajo global KDE

```bash
./run.sh --auto-reload      # Recarga automática al editar .qml
./install_desktop.sh        # Instala lanzador en el menú KDE
```

En **Preferencias del sistema → Teclado → Atajos → Añadir comando**, usa `"/home/juan/Datos/Datos Juan/ProyectosSoftware/agy-bridge-hud/run.sh" --toggle` (ej. `Meta+F12`). El botón **`PIN`** fija la ventana encima (`alwaysOnTop`), `Esc` oculta y `✕` cierra limpiamente.

## Arquitectura modular

- `backend/agy_cli.py`: descubrimiento de binarios, limpieza ANSI y helpers `exec_agy`.
- `backend/agy_auth.py`: autenticación oficial y estado de cuota agotada.
- `backend/agy_telemetry.py`: `usage`, `models`, `agents`, `mcp`, `plugins`, `conversations`, `server`, `remote-control`.
- `backend/agy_runner.py`: ejecución `stream-json`, guardia crítica y persistencia `settings.json`.
- `backend/agy_bridge.py`: fachada unificada hacia QML/IPC.
- `backend/system_monitor.py`, `media_controller.py`, `device_control.py`, `app_launcher.py`, `debug_bus.py`.
