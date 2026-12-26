# Changelog

Resumen de evolución de **AGY Bridge HUD** basado en el historial Git del repositorio.

## V4.3 — Paleta `Ctrl+K`, Xisqua ampliado, editor de misiones e integración KDE
- **Xisqua (`#1`, `#2`, `#3`, `#7`, `#11`):** enrutamiento dinámico para abrir/cerrar apps del catálogo completo `.desktop` (con protección de procesos críticos), caché *warm* de `faster-whisper` con TTL (`whisperKeepAliveSec`), consultas locales instantáneas sin cuota (`hora`, `fecha`, `disco`, `batería`, `clima` con `defaultCity`), ventana de seguimiento sin wake word (`followUpSec`), `barge-in` manual y acústico opcional (`bargeInEnabled`), y limpieza de caché TTS / modelos Whisper inactivos desde `05-B`.
- **Paleta de comandos (`#5`):** `qml/components/CommandPalette.qml` accesible con `Ctrl+K` o botón `⌘K`.
- **Misiones y automatizaciones (`#6`):** nuevo módulo `01-D Misiones` con editor visual de `config/missions.json`, `AUTO-ECO` por batería baja y toggle de autostart KDE.
- **KDE Plasma nativo (`#8`):** `backend/kde_integration.py` y módulo `01-E KDE` (Spectacle captura→`02-B Consola`, escritorios virtuales KWin y KDE Connect).
- **Cierre limpio (`#4`):** teardown ordenado del motor QML en `main.py` (`0` avisos `TypeError: Cannot read property ... of null` al cerrar).
- **Pruebas unitarias (`#9`):** suite en `tests/` (`unittest`, compatible con `pytest`) con 14 tests cubriendo `voice_router`, `agy_runner`, `app_launcher`, `kde_integration` y limpieza de caché.
- *Omitida según solicitud:* sincronización automática de `Theme.qml` con `GothZen.colors` (`#10`).

## V4.2 — Unificación `AG-02` y Tooltips GothZen (`bff0c1c`)
- Se unificaron `01-B Núcleo IA`, `CO-02 Consola` y `MC-03 MCP/Remoto` en un único sector **`AG-02 AGY BRIDGE`** con 7 módulos (`02-A Núcleo`, `02-B Consola`, `02-C Config`, `02-D MCP`, `02-E Plugins`, `02-F Convs`, `02-G Infra`).
- Se simplificó el riel superior a 5 sectores (`CR-01`, `AG-02`, `SY-03`, `DB-04`, `VZ-05`) con `Ctrl+1` a `Ctrl+5`.
- Se eliminaron `qml/views/AgyConsoleView.qml` y `qml/views/McpControlView.qml`.
- Se añadió **`HudTip.qml`** con estética GothZen en pestañas, paneles, botones, medidores, filas MCP, barra multimedia, controles de ventana y riel lateral.
- Modo compacto automático en `FocusStage.qml` para 6+ pestañas, evitando truncamiento (`...`) en `AG-02`.
- Actualización de `_TAB_MAP` en `main.py`, ayuda en `ctl.py` y destinos de navegación por voz en `backend/voice_router.py`.

## V4.1 — `FocusStage`, lanzador dividido y corrección de música (`d643f69`)
- Corrección de reproducción de música por voz en Strawberry (`_player_rank`, `playMusic()`, `pauseMusic()` en `backend/media_controller.py`).
- Arquitectura centralizada **`FocusStage`** con `Loader` perezoso para ahorrar RAM/CPU en módulos inactivos.
- División del lanzador en **Favoritas** (`config/apps.json`) y **Todas** (escáner `.desktop` categorizado con búsqueda y fijado `★`).
- Proveedor **`SystemIconProvider`** (`image://sysicon/...`) para cargar íconos reales del tema GothZen con caché y respaldo `breeze-dark`.
- Iconografía vectorial monocroma (`HudIcon.qml`), comando `ctl.py module <0-8>` y filtro de avisos benignos `qt.svg`.

## V4.0 — Rediseño visual GothZen (`7980fe9`)
- Nuevo sistema de tokens `qml/theme/Theme.qml` basado en `GothZen.colors`, inspirado en *3 Body Problem (Basement Lab)* y *Silo S3 (Lookdev)*.
- Nuevos componentes `HexCluster.qml` y `ThermalBar.qml`; rediseño integral de `Main.qml` y todas las vistas.

## V3.x — Voz offline Xisqua y arquitectura modular
- **`ba35a62`**: `faster-whisper` local en español para órdenes, lectura en voz alta de respuestas de AGY, enrutamiento Strawberry/cerrar/detener y scroll fijo al final de consola.
- **`5cf65be`**: Sustitución de `espeak-ng` por voces neurales offline **Piper TTS** en español latino (`Laura`, `Claude`, `Daniela`).
- **`63c6ddf`**: Enrutamiento instantáneo de apps KDE (`kcalc`, `kwrite`, etc.) y selector de voz.
- **`17b4b45`**: Desacople de apps GUI con `systemd-run --user --collect` y colapso de avisos `unsandboxed` en stderr.
- **`912dd37`**: Corrección de captura PipeWire usando `pw-cat --raw` (`s16le`) en lugar de cabecera Sun `.au`.
- **`713e96c`**: Integración inicial de **Xisqua** (`Vosk` + PipeWire + gate RMS VAD).
- **`aedc32d`**: Versión modular inicial de AGY Bridge HUD v3 con `DebugBus`, IPC JSON, `ctl.py`, guardia crítica y soporte `agy 1.6.4`.
