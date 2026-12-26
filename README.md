# AGY Bridge HUD — Puente de Mando (V4.3)

Panel de control autónomo e **independiente** en **PyQt6 + QML** para Linux / KDE Plasma (Wayland). Diseñado con la paleta del tema **GothZen** fusionada con estética sci-fi de consola técnica (*3 Body Problem · Basement Lab* y *Silo S3 · Lookdev*): esquinas `0px`, marcos finos (`hairline`), bloques activos invertidos, iconografía vectorial monocroma y tooltips contextuales (`HudTip`) en toda la interfaz.

Integra **`agy` CLI**, **Antigravity 2.0**, telemetría del hardware, lanzador dividido con íconos reales del sistema, control nativo del PC (`nmcli`, `bluetoothctl`, PowerDevil `qdbus-qt6`, `wl-copy`/`wl-paste`, `notify-send`), multimedia MPRIS/PipeWire, asistente de voz offline **Xisqua** y depuración en vivo por UI y CLI.

> **Independiente:** funciona sin depender de otros proyectos del ecosistema local ni de servicios en la nube para voz, iconos o control del escritorio.

---

## Vistas y módulos (`Ctrl+1` a `Ctrl+5`)

Todas las vistas usan **`FocusStage`** (carga perezosa vía `Loader`): solo el módulo activo se instancia en memoria, mientras los inactivos permanecen colapsados en pestañas superiores.

| Atajo | Código y Vista | Módulos enfocados |
| --- | --- | --- |
| `Ctrl+1` | **`CR-01` PUENTE** | `01-A Telemetría` (CPU, RAM, disco, batería/AC, temperaturas `hwmon`, alertas proactivas y controles PC/misión) · `01-B Favoritas` (apps fijadas en `config/apps.json` con íconos GothZen) · `01-C Todas` (catálogo completo `.desktop` categorizado, búsqueda instantánea y fijado con `★`) · `01-D Misiones` (editor visual de `config/missions.json`, `AUTO-ECO` batería baja y autostart KDE) · `01-E KDE` (Spectacle captura→Consola AGY, escritorios virtuales KWin y KDE Connect) |
| `Ctrl+2` | **`AG-02` AGY BRIDGE** | `02-A Núcleo` (cuota semanal, cuenta activa, Antigravity 2.0 y órdenes rápidas) · `02-B Consola` (streaming `stream-json` con scroll pegado al final y guardia crítica) · `02-C Config` (modelo↔esfuerzo, modo, permisos `ADMIN`/`SANDBOX`/`SEGURO`, agente, proyecto, workspace y `--resume`) · `02-D MCP` (enable/disable real de servidores MCP) · `02-E Plugins` (`agy plugin list --json` y toggle) · `02-F Convs` (retomar, compactar, eliminar) · `02-G Infra` (servidor AGY compartido, daemon `remote-control`, AGY Hub `:4400`, Agent View y agentes registrados) |
| `Ctrl+3` | **`SY-03` SISTEMA** | `03-A Histórico` (curvas en vivo de CPU, RAM y red) · `03-B Térmico & Núcleos` (sensores `hwmon` y carga por hilo) · `03-C Procesos` (principales procesos por RAM con `SIGTERM` seguro y confirmación crítica para PIDs ≤ 1000 o daemons esenciales) |
| `Ctrl+4` | **`DB-04` DEBUG** | `04-A Flujo en Vivo` (`DebugBus` con filtros por nivel/texto) · `04-B Herramientas` (auto-test, Hot-Reload QML seguro con validación previa, Auto-Reload, snapshot PNG y atajos CLI) |
| `Ctrl+5` | **`VZ-05` VOZ** | `05-A Enlace de Voz` (estado en vivo, nivel RMS, activación manual y prueba rápida de órdenes) · `05-B Personalización` (nombre, pronunciación, frases wake, sensibilidad VAD, motor STT y voz neural Piper) |

---

## Asistente de voz offline — Xisqua (`VZ-05`)

- **Wake word ligera:** `Vosk` (`vosk-model-small-es-0.42`) en modo gramática con captura `pw-cat --record --raw` (`s16le` 16 kHz) y gate RMS VAD (≈ 0% CPU en silencio). Se activa con **«Hola Xisqua»** (pronunciado *Shiscua*) o las variantes fonéticas configurables en `config/voice.json`.
- **Reconocimiento de órdenes:** **`faster-whisper`** local (`int8`, modelo configurable — actualmente `small` en español con prompt contextual de apps/lugares) pasando PCM `float32` directo y liberando RAM al terminar.
- **Voz de respuesta neural offline (Piper TTS):** voces en español latino seleccionables desde `05-B`:
  - `piper:es_MX-laura-high` — Laura (MX)
  - `piper:es_MX-claude-high` — Claude (MX)
  - `piper:es_AR-daniela-high` — Daniela (AR)
- **Enrutamiento híbrido:** las órdenes locales (abrir/cerrar **cualquier app `.desktop` instalada**, música Strawberry/MPRIS, volumen, brillo, Wi-Fi, Bluetooth, modos de misión, escritorios KWin, captura→análisis, hora/fecha/disco/batería/clima de ciudad predeterminada, cambiar pestaña) se ejecutan al instante sin gastar cuota; las consultas abiertas u órdenes complejas se envían a AGY y su respuesta también se lee en voz alta.
- **Modo *warm* + seguimiento + *barge-in*:** Whisper se mantiene en RAM durante `whisperKeepAliveSec` (180 s por defecto) antes de descargarse automáticamente; incluye ventana de seguimiento sin repetir wake (`followUpSec`), interrupción manual/acústica opcional (`bargeInEnabled`) y limpieza de caché TTS / modelos Whisper inactivos desde `05-B`.

---

## Paleta de comandos (`Ctrl+K`)

Búsqueda unificada estilo KRunner GothZen sobre vistas/módulos, modos de misión, acciones rápidas (incluidas capturas Spectacle y escritorios KWin), aplicaciones favoritas, catálogo completo `.desktop` y envío directo de órdenes a `AG-02 · 02-B Consola`.

---

## Seguridad y permisos de AGY

- **`ADMIN` (`auto`, predeterminado):** administración local sin bloqueos con **Confirmación Crítica** automática para patrones destructivos (`rm -rf`, formateo/particionado, apagado/reinicio, `systemctl disable/mask`, `chmod/chown` masivo en `/`, `DROP/TRUNCATE TABLE`, `git push --force`/`reset --hard`, `dnf remove`/`rpm -e`).
- **`SANDBOX` (`--sandbox`):** ejecución aislada.
- **`SEGURO` (`safe`):** allowlist estricta de comandos de solo lectura.
- **Cambio de cuenta por cuota agotada:** detecta errores `429 / RESOURCE_EXHAUSTED` y ofrece cambio guiado (`agy logout` + `agy login`) desde el núcleo IA o la consola.

---

## Control por CLI (`ctl.py`)

Con el HUD en ejecución puedes controlarlo y depurarlo desde cualquier terminal (usa `AGY_HUD_IPC=nombre` para instancias aisladas):

```bash
# Estado y diagnóstico
./run.sh ctl ping
./run.sh ctl status
./run.sh ctl selftest
./run.sh ctl logs --follow [--level ERROR]
./run.sh ctl clear-logs

# Ventana, navegación y UI en vivo
./run.sh ctl show | hide | toggle | quit
./run.sh ctl pin on|off
./run.sh ctl tab <0-4|puente|agy|sistema|debug|voz>   # aliases: consola, mcp, plugins, conv
./run.sh ctl module <0-8>
./run.sh ctl reload
./run.sh ctl snapshot logs/ui.png
./run.sh ctl clipboard

# AGY Bridge (AG-02)
./run.sh ctl agy [--force] "orden"
./run.sh ctl agy-new | agy-kill | agy-compact
./run.sh ctl agy-mode plan|accept-edits|auto
./run.sh ctl agy-perm auto|sandbox|safe
./run.sh ctl agy-model <id> | agy-agent <nombre> | agy-project <nombre> | agy-resume on|off
./run.sh ctl agy-auth status|switch|login|logout|dismiss
./run.sh ctl agy-server status|start|stop|restart | agy-hub | agy-agentview
./run.sh ctl mcp [list | toggle <nombre> on|off]
./run.sh ctl agy-plugins | agy-plugin-toggle <nombre> on|off | agy-convs

# Dispositivo, apps, multimedia y voz
./run.sh ctl device wifi on|off | bt on|off | brightness 75 | power balanced | mission enfoque | refresh
./run.sh ctl media play|pause|next|prev|stop|cycle|mute|mic-mute|vol 60|mic 80
./run.sh ctl app list | launch <id_o_binario>
./run.sh ctl voice status|on|off|trigger|chime|stop-speaking|storage|clear-cache|clear-whisper
./run.sh ctl voice say "abre strawberry"
./run.sh ctl kde status|refresh|desktop-next|desktop-prev|show-desktop|capture [region|active|fullscreen] [--analyze]
./run.sh ctl palette
```

---

## Instalación, ejecución y atajo global (KDE Wayland)

### Requisitos principales
- Linux con KDE Plasma (probado en Fedora Wayland), Python 3, **PyQt6** (incluyendo `QtQuick`, `QtNetwork`, `QtQml`), `dbus-python`, `psutil`, `numpy`.
- Utilidades de escritorio: `qdbus-qt6`, `nmcli`, `bluetoothctl`, `wpctl`, `wl-copy`/`wl-paste`, `notify-send`, `systemd-run`.
- Opcionales para voz offline (`VZ-05`): `pw-cat`, `vosk` + `vosk-model-small-es-0.42`, `faster-whisper`, `piper` con modelos `.onnx` en `~/.local/share/agy-bridge-hud/`.
- **`agy` CLI** en el `PATH` (opcionalmente Antigravity 2.0 y Konsole para cambio de cuenta).

### Comandos

```bash
./run.sh                    # Inicia el HUD
./run.sh --toggle           # Muestra u oculta la instancia activa
./run.sh --auto-reload      # Recarga automática al editar archivos .qml
./install_desktop.sh        # Instala el lanzador agy-bridge-hud.desktop en el menú KDE
```

En **Preferencias del sistema → Teclado → Atajos → Añadir comando**, apunta a:

```text
"/ruta/a/agy-bridge-hud/run.sh" --toggle
```

Sugerencia: asignar **`Meta+F12`**. El botón **`PIN`** fija la ventana encima (`alwaysOnTop`), **`Esc`** oculta y **`✕`** cierra limpiamente.

---

## Estructura del proyecto

```text
agy-bridge-hud/
├── main.py                      # Host Qt/QML, Hot-Reload seguro, IPC JSON, supresión de avisos SVG externos
├── ctl.py                       # Controlador CLI sobre QLocalSocket
├── run.sh                       # Lanzador unificado (HUD y ./run.sh ctl ...)
├── install_desktop.sh           # Instalador .desktop para KDE Plasma
├── config/
│   ├── apps.json                # Favoritas y metadatos de íconos (.desktop)
│   ├── missions.json            # Modos de misión (normal, enfoque, dev, reunion)
│   ├── settings.json            # Modelo, esfuerzo, modo, workspaces y preferencias AGY
│   └── voice.json               # Configuración de Xisqua (wake phrases, VAD, Whisper, Piper)
├── backend/
│   ├── agy_cli.py               # Descubrimiento de binarios, limpieza ANSI y exec_agy
│   ├── agy_auth.py              # Estado de sesión, logout/login y detección de cuota agotada
│   ├── agy_telemetry.py         # usage, models, agents, mcp, plugins, conversations, server, remote-control
│   ├── agy_runner.py            # Ejecución stream-json, guardia crítica y persistencia settings.json
│   ├── agy_bridge.py            # Fachada unificada de AGY hacia QML/IPC
│   ├── app_launcher.py          # Favoritas + escáner completo .desktop categorizado y búsqueda
│   ├── icon_provider.py         # Proveedor image://sysicon/... con caché y tema GothZen -> breeze-dark
│   ├── kde_integration.py       # Spectacle captura->AGY, escritorios KWin Wayland y KDE Connect
│   ├── device_control.py        # Wi-Fi, Bluetooth, brillo/PowerDevil, portapapeles, editor misiones y automatizaciones
│   ├── media_controller.py      # MPRIS D-Bus (ranking de reproductores dedicados) + PipeWire wpctl async
│   ├── system_monitor.py        # Telemetría CPU/RAM/disco/batería/red/hwmon/procesos
│   ├── debug_bus.py             # Ring buffer, contador QML/runtime y log rotativo (logs/bridge.log)
│   ├── voice_assistant.py       # Controlador Qt de Xisqua y ciclo de vida del worker
│   ├── voice_worker.py          # Subproceso aislado Vosk + pw-cat --raw + faster-whisper int8
│   ├── voice_router.py          # Normalización fonética y enrutamiento local de órdenes sin cuota
│   └── voice_sounds.py          # Chimes sintetizados, caché TTS y reproducción Piper neural
└── qml/
    ├── theme/
    │   ├── Theme.qml            # Tokens exactos de GothZen.colors y tipografías
    │   └── qmldir
    ├── components/
    │   ├── ActionButton.qml     # Botón táctico con icono vectorial y HudTip
    │   ├── ArcGauge.qml         # Dial segmentado tipo criogenia
    │   ├── FocusStage.qml       # Contenedor central dinámico con Loader perezoso y pestañas compactas
    │   ├── CommandPalette.qml   # Paleta rápida Ctrl+K estilo KRunner GothZen
    │   ├── HexCluster.qml       # Clúster hexagonal de nodos de telemetría
    │   ├── HudIcon.qml          # Iconografía vectorial monocroma sin emojis
    │   ├── HudPanel.qml         # Marco fino estilo Silo/3BP con tooltip en cabecera
    │   ├── HudTip.qml           # ToolTip estilizado GothZen
    │   ├── McpRow.qml           # Fila de control para servidores MCP y plugins
    │   ├── MediaBar.qml         # Barra multimedia MPRIS + volumen/mic
    │   ├── Sparkline.qml        # Gráfica temporal de métricas
    │   └── ThermalBar.qml       # Barra vertical térmica hwmon
    ├── views/
    │   ├── BridgeView.qml       # CR-01 PUENTE (01-A..01-C)
    │   ├── AgyBridgeView.qml    # AG-02 AGY BRIDGE (02-A..02-G)
    │   ├── SystemView.qml       # SY-03 SISTEMA (03-A..03-C)
    │   ├── DebugView.qml        # DB-04 DEBUG (04-A..04-B)
    │   └── VoiceView.qml        # VZ-05 VOZ (05-A..05-B)
    └── Main.qml                 # Ventana principal, riel lateral, barra superior y tiras de estado
```

## Desarrollo

- Ver historial de cambios en [CHANGELOG.md](CHANGELOG.md).
- Rama activa de trabajo: `feat/v4-gothzen-hud`.
- Verificación rápida sin abrir ventana:

```bash
python3 -m py_compile main.py ctl.py backend/*.py tests/*.py
python3 -m unittest discover -s tests -v
./run.sh ctl selftest
```
