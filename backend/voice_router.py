"""Spanish phonetic wake-word matcher and zero-quota local command router for Xisqua."""

from __future__ import annotations

import difflib
import re
import unicodedata


_NUM_WORDS = {
    "cero": 0, "diez": 10, "quince": 15, "veinte": 20, "veinticinco": 25,
    "treinta": 30, "cuarenta": 40, "cincuenta": 50, "sesenta": 60,
    "setenta": 70, "ochenta": 80, "noventa": 90, "cien": 100, "ciento": 100,
    "mitad": 50, "maximo": 100, "minimo": 10,
}

_APP_ALIASES: dict[str, list[str]] = {
    "antigravity2": ["antigravity", "anti gravity", "antigravity dos", "antigravity 2"],
    "agy_tui": ["agy", "terminal agy", "cli agy"],
    "opencode": ["opencode", "open code"],
    "obsidian": ["obsidian", "obsidiana", "notas", "cerebro"],
    "vscode": ["vscode", "vs code", "visual studio", "codigo", "editor de codigo"],
    "konsole": ["konsole", "consola", "terminal"],
    "dolphin": ["dolphin", "archivos", "carpeta", "explorador"],
    "artcraft": ["artcraft", "art craft"],
    "qgis": ["qgis", "mapas", "sig"],
    "chrome_eonaria": ["chrome", "google chrome", "eonaria"],
    "firefox": ["firefox", "navegador"],
    "vlc": ["vlc", "reproductor"],
    "libreoffice": ["libreoffice", "libre office", "office", "documentos", "procesador de texto"],
}

_SYSTEM_BIN_ALIASES: dict[str, tuple[str, list[str]]] = {
    "kcalc": ("Calculadora", ["calculadora", "kcalc", "calcular"]),
    "kwrite": ("KWrite", ["kwrite", "kate", "bloc de notas", "editor de texto", "manejo de texto", "texto"]),
    "okular": ("Okular", ["okular", "lector pdf", "pdf"]),
    "gwenview": ("Gwenview", ["gwenview", "visor de imagenes", "imagenes", "fotos"]),
    "systemsettings": ("Preferencias", ["preferencias", "configuracion", "ajustes"]),
    "plasma-systemmonitor": ("Monitor del sistema", ["monitor del sistema", "administrador de tareas"]),
    "spectacle": ("Spectacle", ["spectacle"]),
    "strawberry": ("Strawberry", ["strawberry", "straw berry", "estroberi", "reproductor de musica", "reproductores de musica"]),
}

_CLOSEABLE_BINS: dict[str, tuple[str, list[str]]] = {
    **_SYSTEM_BIN_ALIASES,
    "vlc": ("VLC", ["vlc"]),
    "firefox": ("Firefox", ["firefox", "navegador"]),
}


def strip_accents(text: str) -> str:
    nfd = unicodedata.normalize("NFD", text or "")
    return "".join(ch for ch in nfd if unicodedata.category(ch) != "Mn")


def normalize_text(text: str) -> str:
    clean = strip_accents(text).lower()
    clean = re.sub(r"[^a-z0-9\s]", " ", clean)
    return re.sub(r"\s+", " ", clean).strip()


def phonetic_key(word: str) -> str:
    """Collapses Spanish/foreign sibilant and velar spellings so 'Xisqua' == 'Shiscua' == 'Chiscua'."""
    w = normalize_text(word).replace(" ", "")
    if not w:
        return ""
    w = w.replace("sh", "s").replace("ch", "s").replace("x", "s").replace("z", "s")
    w = re.sub(r"c([ei])", r"s\1", w)
    # Preserve 'u' in 'qua/quo' (e.g., Xisqua == Shiscua == siskua) while collapsing 'que/qui'.
    w = re.sub(r"qu([ei])", r"k\1", w)
    w = w.replace("qu", "ku").replace("c", "k")
    w = w.replace("v", "b").replace("h", "")
    # Collapse repeated chars
    w = re.sub(r"(.)\1+", r"\1", w)
    return w


def build_wake_grammar(assistant_name: str = "Xisqua", wake_phrases: list[str] | None = None, greeting_words: list[str] | None = None) -> list[str]:
    """Builds a compact phrase list for Vosk grammar-mode wake-word detection."""
    phrases: set[str] = set()
    greetings = [normalize_text(g) for g in (greeting_words or ["hola", "oye"]) if normalize_text(g)]
    name_norm = normalize_text(assistant_name)
    if name_norm:
        for g in greetings[:3]:
            phrases.add(f"{g} {name_norm}")
    for p in (wake_phrases or []):
        np = normalize_text(p)
        if np:
            phrases.add(np)
    ordered = sorted(phrases)
    ordered.append("[unk]")
    return ordered


def match_wake_grammar(text: str, wake_phrases: list[str], assistant_name: str = "Xisqua") -> bool:
    """Checks strictly whether Vosk grammar output matches an approved wake phrase."""
    norm = normalize_text(text)
    if not norm or norm == "unk":
        return False
    accepted = {normalize_text(p) for p in wake_phrases if normalize_text(p)}
    for g in ("hola", "oye", "ola", "ey", "hey", "ok"):
        an = normalize_text(assistant_name)
        if an:
            accepted.add(f"{g} {an}")
    # Check exact match or substring match against any multi-word wake phrase.
    for phrase in accepted:
        if len(phrase.split()) < 2:
            continue
        if phrase in norm:
            return True
    return False


def detect_wake_word(
    transcript: str,
    assistant_name: str = "Xisqua",
    aliases: list[str] | None = None,
    greeting_words: list[str] | None = None,
    require_greeting: bool = True,
) -> tuple[bool, str]:
    """Returns (matched, trailing_command) when wake phrase appears in transcript."""
    norm = normalize_text(transcript)
    if not norm:
        return False, ""

    tokens = norm.split()
    greetings = {normalize_text(g) for g in (greeting_words or ["hola", "ola", "oye", "ey", "hey", "ok"])}
    raw_targets = [assistant_name, *(aliases or [])]
    target_norms = [normalize_text(t) for t in raw_targets if t.strip()]
    target_keys = {phonetic_key(t) for t in target_norms if phonetic_key(t)}
    base_key = phonetic_key(assistant_name) or "siska"

    def _matches_target(candidate: str) -> bool:
        ck = phonetic_key(candidate)
        if not ck or len(ck) < 3:
            return False
        if ck in target_keys:
            return True
        if difflib.SequenceMatcher(None, ck, base_key).ratio() >= 0.72:
            return True
        for tk in target_keys:
            if len(tk) >= 4 and difflib.SequenceMatcher(None, ck, tk).ratio() >= 0.80:
                return True
        return False

    # Scan single tokens and joined bigrams (e.g., "shis cua" -> "shiscua").
    for i, tok in enumerate(tokens):
        has_greeting = (i > 0 and tokens[i - 1] in greetings) or (i > 1 and tokens[i - 2] in greetings)
        if require_greeting and not has_greeting:
            continue

        if i + 1 < len(tokens):
            joined = tok + tokens[i + 1]
            if _matches_target(joined):
                trailing = " ".join(tokens[i + 2:]).strip()
                return True, trailing

        if _matches_target(tok):
            trailing = " ".join(tokens[i + 1:]).strip()
            return True, trailing

    return False, ""


def _extract_percent(norm: str) -> int | None:
    m = re.search(r"\b(\d{1,3})\b", norm)
    if m:
        return max(0, min(100, int(m.group(1))))
    for word, val in _NUM_WORDS.items():
        if re.search(rf"\b{word}\b", norm):
            return val
    return None


_PROTECTED_CLOSE_BINS = {
    "systemd", "kwin_wayland", "kwin_x11", "plasmashell", "dbus-daemon",
    "dbus-broker", "sddm", "pipewire", "wireplumber", "networkmanager",
    "powerdevil", "polkitd", "xdg-desktop-portal", "logind", "python",
    "python3", "bash", "sh", "zsh", "konsole", "agy", "antigravity",
    "antigravity2", "opencode", "ssh", "sshd", "sudo",
}


def _match_system_app(target_phrase: str, system_apps: list[dict] | None) -> dict | None:
    """Matches a spoken Spanish app phrase against the full .desktop catalog."""
    if not target_phrase or not system_apps:
        return None
    norm_t = normalize_text(target_phrase)
    if len(norm_t) < 2:
        return None

    best_score = 0.0
    best_app: dict | None = None
    for app in system_apps:
        name = normalize_text(str(app.get("name", "")))
        desktop_id = normalize_text(str(app.get("desktopId", "")).replace(".", " ").replace("-", " ").replace("_", " "))
        cmd = app.get("command") or []
        exe = normalize_text(str(cmd[0]).rsplit("/", 1)[-1]) if cmd else ""
        if not name:
            continue

        score = 0.0
        if norm_t == name or (exe and norm_t == exe):
            score = 1.0
        elif name.startswith(norm_t) and len(norm_t) >= 3:
            score = 0.92
        elif re.search(rf"\b{re.escape(norm_t)}\b", name):
            score = 0.88
        elif exe and re.search(rf"\b{re.escape(norm_t)}\b", exe) and len(norm_t) >= 3:
            score = 0.85
        elif len(name) >= 4 and re.search(rf"\b{re.escape(name)}\b", norm_t):
            score = 0.84
        elif desktop_id and len(norm_t) >= 4 and re.search(rf"\b{re.escape(norm_t)}\b", desktop_id):
            score = 0.78
        else:
            ratio = difflib.SequenceMatcher(None, norm_t, name).ratio()
            if ratio >= 0.80:
                score = max(0.78, ratio * 0.90)
        if score > best_score:
            best_score = score
            best_app = app

    return best_app if best_score >= 0.78 else None


def _extract_city(raw_text: str, default_city: str = "") -> str:
    """Extracts a city name after 'en <ciudad>' preserving original accents/capitalization."""
    cleaned = re.sub(r"[?.!,;]+$", "", (raw_text or "").strip())
    m = re.search(r"\b(?:en|de|para)\s+([A-Za-zÁÉÍÓÚÜÑáéíóúüñ][A-Za-zÁÉÍÓÚÜÑáéíóúüñ\s\-]{1,40})$", cleaned, re.IGNORECASE)
    if m:
        candidate = m.group(1).strip()
        cand_norm = normalize_text(candidate)
        if cand_norm not in ("conjunto", "general", "linea", "directo", "este momento", "mi ciudad", "casa", "aqui", "aca"):
            return candidate
    return (default_city or "").strip()


def route_command(
    transcript: str,
    apps: list[dict] | None = None,
    system_apps: list[dict] | None = None,
    default_city: str = "",
) -> dict:
    """Classifies a spoken command into a fast local action or an AGY agent prompt.

    Returns dict with keys: kind ('cancel'|'local'|'agy'), action, value, reply, prompt.
    """
    norm = normalize_text(transcript)
    if not norm:
        return {"kind": "cancel", "reply": ""}

    # Cancel / dismiss / stop speaking
    if norm in ("cancela", "cancelar", "nada", "olvidalo", "no importa", "deja asi", "silencio", "callate", "basta", "gracias nada"):
        return {"kind": "cancel", "reply": "Entendido." if norm not in ("silencio", "callate", "basta") else ""}

    # Stop active AGY agent
    if any(p in norm for p in ("deten el agente", "deten la tarea", "para la tarea", "para agy", "cancela la tarea", "parada de emergencia")):
        return {"kind": "local", "action": "agy_kill", "reply": "Deteniendo agente."}

    # KWin desktop controls MUST precede generic media next/prev ('siguiente escritorio').
    if re.search(r"\b(siguiente escritorio|escritorio siguiente|cambia de escritorio)\b", norm):
        return {"kind": "local", "action": "kde_desktop_next", "reply": "Siguiente escritorio."}
    if re.search(r"\b(escritorio anterior|regresa al escritorio)\b", norm):
        return {"kind": "local", "action": "kde_desktop_prev", "reply": "Escritorio anterior."}
    if re.search(r"\b(muestra el escritorio|minimiza todo)\b", norm):
        return {"kind": "local", "action": "kde_show_desktop", "reply": "Mostrando escritorio."}

    # Media playback
    if re.search(r"\b(pausa|pausar|deten|detener|deten la musica|para la musica|para la reproduccion|detener musica|stop)\b", norm):
        return {"kind": "local", "action": "media_pause", "reply": "Reproducción detenida."}
    if re.search(r"\b(reproduce|reproducir|pon musica|pon la musica|dale play|inicia la musica|arranca la musica|continua|reanuda|play|sigue la musica)\b", norm):
        return {"kind": "local", "action": "media_play", "reply": "Reproduciendo."}
    if re.search(r"\b(siguiente|proxima|otra cancion|salta|pasa de cancion)\b", norm):
        return {"kind": "local", "action": "media_next", "reply": "Siguiente pista."}
    if re.search(r"\b(anterior|cancion anterior|regresa la cancion)\b", norm):
        return {"kind": "local", "action": "media_prev", "reply": "Pista anterior."}

    # Volume & microphone
    if re.search(r"\b(silencia el microfono|apaga el microfono|mutea el microfono|mutear microfono)\b", norm):
        return {"kind": "local", "action": "mic_mute", "value": True, "reply": "Micrófono silenciado."}
    if re.search(r"\b(activa el microfono|enciende el microfono|desmutea el microfono)\b", norm):
        return {"kind": "local", "action": "mic_mute", "value": False, "reply": "Micrófono activo."}
    if re.search(r"\b(silencia|mutea|quita el sonido|sin sonido|pon en silencio)\b", norm):
        return {"kind": "local", "action": "mute", "value": True, "reply": "Audio silenciado."}
    if re.search(r"\b(quita el silencio|activa el sonido|desmutea|pon sonido)\b", norm):
        return {"kind": "local", "action": "mute", "value": False, "reply": "Audio activado."}
    if "volumen" in norm:
        pct = _extract_percent(norm)
        if pct is not None:
            return {"kind": "local", "action": "vol_set", "value": pct, "reply": f"Volumen al {pct} por ciento."}
        if any(w in norm for w in ("sube", "mas", "arriba", "aumenta")):
            return {"kind": "local", "action": "vol_delta", "value": 10, "reply": "Subiendo volumen."}
        if any(w in norm for w in ("baja", "menos", "abajo", "reduce")):
            return {"kind": "local", "action": "vol_delta", "value": -10, "reply": "Bajando volumen."}

    # Brightness
    if "brillo" in norm or "pantalla mas oscura" in norm or "pantalla mas clara" in norm:
        pct = _extract_percent(norm)
        if pct is not None:
            lvl = max(10, pct)
            return {"kind": "local", "action": "brightness_set", "value": lvl, "reply": f"Brillo al {lvl} por ciento."}
        if any(w in norm for w in ("sube", "mas", "arriba", "aumenta", "clara")):
            return {"kind": "local", "action": "brightness_delta", "value": 15, "reply": "Subiendo brillo."}
        if any(w in norm for w in ("baja", "menos", "abajo", "reduce", "oscura")):
            return {"kind": "local", "action": "brightness_delta", "value": -15, "reply": "Bajando brillo."}

    # Wi-Fi & Bluetooth
    if "wifi" in norm or "wi fi" in norm or "red inalambrica" in norm:
        if any(w in norm for w in ("apaga", "desactiva", "corta")):
            return {"kind": "local", "action": "wifi", "value": False, "reply": "Apagando Wi-Fi."}
        if any(w in norm for w in ("enciende", "activa", "prende")):
            return {"kind": "local", "action": "wifi", "value": True, "reply": "Encendiendo Wi-Fi."}
    if "bluetooth" in norm or "blueto" in norm or "bt" in norm.split():
        if any(w in norm for w in ("apaga", "desactiva")):
            return {"kind": "local", "action": "bt", "value": False, "reply": "Apagando Bluetooth."}
        if any(w in norm for w in ("enciende", "activa", "prende")):
            return {"kind": "local", "action": "bt", "value": True, "reply": "Encendiendo Bluetooth."}

    # Power profiles & mission modes
    if "modo ahorro" in norm or "ahorro de energia" in norm:
        return {"kind": "local", "action": "power", "value": "power-saver", "reply": "Modo ahorro activado."}
    if "modo rendimiento" in norm or "maximo rendimiento" in norm:
        return {"kind": "local", "action": "power", "value": "performance", "reply": "Modo rendimiento activado."}
    if "modo equilibrado" in norm or "modo balanceado" in norm:
        return {"kind": "local", "action": "power", "value": "balanced", "reply": "Modo equilibrado activado."}
    for mid, keywords in (
        ("enfoque", ("modo enfoque", "concentracion")),
        ("dev", ("modo codigo", "modo programar", "modo desarrollo")),
        ("reunion", ("modo reunion", "modo llamada")),
        ("normal", ("modo normal",)),
    ):
        if any(kw in norm for kw in keywords):
            return {"kind": "local", "action": "mission", "value": mid, "reply": f"Activando modo {mid}."}

    # System quick actions
    if re.search(r"\b(bloquea la pantalla|bloquear pantalla|bloquea el pc|bloquea el equipo)\b", norm):
        return {"kind": "local", "action": "sys_action", "value": "lock", "reply": "Bloqueando pantalla."}
    if re.search(r"\b(analiza|revisa|mira)\s+(la\s+)?(pantalla|captura)\b", norm):
        return {"kind": "local", "action": "kde_capture_analyze", "reply": "Capturando pantalla para analizarla."}
    if re.search(r"\b(captura de pantalla|toma una captura|toma captura|screenshot)\b", norm):
        return {"kind": "local", "action": "sys_action", "value": "screenshot", "reply": "Abriendo captura de pantalla."}

    # HUD navigation
    if re.search(r"\b(muestra el panel|abre el panel|muestra el puente|abre el puente)\b", norm):
        return {"kind": "local", "action": "hud_show", "value": 0, "reply": "Mostrando el puente de mando."}
    if re.search(r"\b(oculta el panel|esconde el panel|cierra el panel|oculta el puente)\b", norm):
        return {"kind": "local", "action": "hud_hide", "reply": "Ocultando panel."}
    for tab_idx, kw in (
        (0, "puente"),
        (1, "agy bridge"), (1, "consola"), (1, "mcp"), (1, "plugins"),
        (2, "sistema"),
        (3, "debug"),
        (4, "voz"),
    ):
        if re.search(rf"\b(abre|muestra|ve a|ir a)\s+(la\s+|el\s+)?{kw}\b", norm):
            return {"kind": "local", "action": "hud_tab", "value": tab_idx, "reply": f"Abriendo vista {kw}."}

    # App closer (safe allowlisted GUI apps + non-critical .desktop catalog apps)
    m_close = re.match(r"^(cierra|cierre|ciera|sierra|si era|cerrar|termina|sal de)\s+(.+)$", norm)
    if m_close:
        close_phrase = m_close.group(2).strip()
        close_phrase = re.sub(r"^(el|la|los|las|un|una|mi|ese|esa)\s+(aplicacion\s+(de|para)\s+)?", "", close_phrase).strip()
        for bin_name, (label, kw_list) in _CLOSEABLE_BINS.items():
            if any(kw == close_phrase or kw in close_phrase for kw in kw_list):
                return {"kind": "local", "action": "close_bin", "value": bin_name, "reply": f"Cerrando {label}."}
        matched_close = _match_system_app(close_phrase, system_apps)
        if matched_close is not None:
            cmd = matched_close.get("command") or []
            exe = str(cmd[0]).rsplit("/", 1)[-1] if cmd else ""
            if exe and exe.lower() not in _PROTECTED_CLOSE_BINS and exe.lower() not in ("flatpak", "env"):
                return {
                    "kind": "local",
                    "action": "close_desktop",
                    "value": exe,
                    "label": str(matched_close.get("name", exe)),
                    "reply": f"Cerrando {matched_close.get('name', exe)}.",
                }

    # App launcher (KDE aliases + favorites apps.json + Spanish aliases + full .desktop catalog)
    m_open = re.match(r"^(abre|abril|abrir|habre|ejecuta|ejecutar|inicia|iniciar|lanza|lanzar)\s+(.+)$", norm)
    if m_open:
        target_phrase = m_open.group(2).strip()
        target_phrase = re.sub(r"^(el|la|los|las|un|una|mi|alguna|algun)\s+(aplicacion\s+(de|para)\s+)?", "", target_phrase).strip()
        # System KDE binaries first when explicitly named (e.g. calculadora, bloc de notas, preferencias)
        for bin_name, (label, kw_list) in _SYSTEM_BIN_ALIASES.items():
            if any(kw == target_phrase or kw in target_phrase for kw in kw_list):
                return {"kind": "local", "action": "launch_bin", "value": bin_name, "reply": f"Abriendo {label}."}
        # Dynamic app names from apps.json
        for app in (apps or []):
            app_id = str(app.get("id", ""))
            app_name = normalize_text(str(app.get("name", "")))
            if not app.get("available", True):
                continue
            if app_name and (app_name == target_phrase or app_name in target_phrase or (len(target_phrase) >= 4 and target_phrase in app_name)):
                return {"kind": "local", "action": "launch_app", "value": app_id, "reply": f"Abriendo {app.get('name', app_id)}."}
        # Spanish aliases mapped to apps.json
        for app_id, kw_list in _APP_ALIASES.items():
            if any(kw in target_phrase for kw in kw_list):
                return {"kind": "local", "action": "launch_app", "value": app_id, "reply": f"Abriendo {target_phrase}."}
        # Full .desktop catalog match (130+ installed applications)
        matched_sys = _match_system_app(target_phrase, system_apps)
        if matched_sys is not None:
            return {
                "kind": "local",
                "action": "launch_desktop",
                "value": str(matched_sys.get("desktopId", "")),
                "reply": f"Abriendo {matched_sys.get('name', target_phrase)}.",
            }

    # Instant local weather / time+weather queries (0 AGY quota)
    wants_time = bool(re.search(r"\b(que hora es|dime la hora|hora actual|la actual)\b", norm))
    wants_date = bool(re.search(r"\b(que dia es|que fecha es|fecha de hoy|dime la fecha)\b", norm))
    wants_weather = bool(re.search(r"\b(clima|pronostico|que tiempo hace|tiempo en|temperatura en|va a llover)\b", norm))
    if wants_weather and not re.search(r"\b(noticias|busca|buscar|investiga)\b", norm):
        city = _extract_city(transcript, default_city=default_city)
        return {
            "kind": "local",
            "action": "speak_weather",
            "value": city,
            "includeTime": wants_time,
            "includeDate": wants_date,
            "reply": "",
        }

    # System status readout (instant, 0 quota) — skip when user asks unrelated compound questions
    is_compound = bool(re.search(r"\b(noticias|busca|buscar|investiga|y dime|y como|y que)\b", norm))
    if not is_compound:
        if re.search(r"\b(cuanta bateria|estado de la bateria|como esta la bateria|porcentaje de bateria)\b", norm):
            return {"kind": "local", "action": "speak_status", "value": "battery", "reply": ""}
        if re.search(r"\b(cuanto disco|espacio libre|espacio en disco|cuanto espacio)\b", norm):
            return {"kind": "local", "action": "speak_status", "value": "disk", "reply": ""}
        if re.search(r"\b(como esta el sistema|como esta el pc|estado del pc|cuanta memoria|cuanta ram)\b", norm):
            return {"kind": "local", "action": "speak_status", "value": "system", "reply": ""}
        if wants_date:
            return {"kind": "local", "action": "speak_status", "value": "date", "reply": ""}
        if wants_time:
            return {"kind": "local", "action": "speak_status", "value": "time", "reply": ""}
        if re.search(r"\b(quien eres|como te llamas)\b", norm):
            return {"kind": "local", "action": "speak_status", "value": "identity", "reply": ""}

    # Everything else goes straight to AGY!
    return {"kind": "agy", "prompt": transcript.strip(), "reply": "En ello."}
