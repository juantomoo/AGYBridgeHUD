# Changelog

Resumen de evolución de **AGY Bridge HUD** basado en el historial Git del repositorio.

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
