"""CLI controller for inspecting, automating, and live-debugging AGY Bridge HUD."""

from __future__ import annotations

import json
import os
import sys
import time
from pathlib import Path

from PyQt6.QtNetwork import QLocalSocket


IPC_NAME = os.environ.get("AGY_HUD_IPC", "agy-bridge-hud-ipc")


def send_cmd(payload: dict, timeout_ms: int = 5000) -> dict:
    sock = QLocalSocket()
    sock.connectToServer(IPC_NAME)
    if not sock.waitForConnected(400):
        return {"ok": False, "error": "AGY Bridge HUD no está ejecutándose"}
    data = (json.dumps(payload, ensure_ascii=False) + "\n").encode("utf-8")
    sock.write(data)
    sock.flush()
    sock.waitForBytesWritten(1000)

    buf = b""
    deadline = time.monotonic() + (timeout_ms / 1000.0)
    while time.monotonic() < deadline:
        if sock.bytesAvailable() > 0 or sock.waitForReadyRead(250):
            buf += bytes(sock.readAll())
            if b"\n" in buf:
                break
        elif sock.state() != QLocalSocket.LocalSocketState.ConnectedState:
            break
    sock.disconnectFromServer()
    line = buf.decode("utf-8", errors="replace").strip().splitlines()
    if not line:
        return {"ok": False, "error": "Sin respuesta del servidor IPC"}
    try:
        return json.loads(line[0])
    except json.JSONDecodeError:
        return {"ok": False, "error": line[0]}


def _print(obj: dict) -> int:
    print(json.dumps(obj, indent=2, ensure_ascii=False))
    return 0 if obj.get("ok") else 1


def _follow_logs(level: str) -> int:
    last_seq = 0
    init = send_cmd({"cmd": "logs", "limit": 20, "level": level, "since_seq": 0})
    if not init.get("ok"):
        return _print(init)
    for e in init.get("entries", []):
        print(f"{e['ts']} [{e['level']:<5}] [{e['source']:<10}] #{e['seq']} {e['message']}", flush=True)
        last_seq = max(last_seq, int(e["seq"]))
    try:
        while True:
            time.sleep(0.5)
            res = send_cmd({"cmd": "logs", "limit": 50, "level": level, "since_seq": last_seq})
            if not res.get("ok"):
                print(f"[DISCONNECTED] {res.get('error')}", file=sys.stderr)
                return 1
            for e in res.get("entries", []):
                print(f"{e['ts']} [{e['level']:<5}] [{e['source']:<10}] #{e['seq']} {e['message']}", flush=True)
                last_seq = max(last_seq, int(e["seq"]))
    except KeyboardInterrupt:
        return 0


def main(argv: list[str]) -> int:
    if len(argv) < 2 or argv[1] in ("-h", "--help", "help"):
        print(
            "Uso: ctl.py <comando> [args]\n"
            "  ping | status | selftest\n"
            "  show | hide | toggle | pin <on|off> | quit\n"
            "  tab <0-4|puente|agy|sistema|debug|voz> (aliases: consola, mcp, plugins, conv)\n"
            "  module <0-8>                    Cambia el módulo enfocado en la vista activa\n"
            "  reload                          Recarga QML segura en vivo\n"
            "  snapshot [ruta.png]             Captura real de la ventana en PNG\n"
            "  logs [--limit N] [--level LVL] [--follow]\n"
            "  clear-logs | clipboard\n"
            "  agy [--force] <prompt...>\n"
            "  agy-new | agy-kill | agy-mode <plan|accept-edits|auto> | agy-perm <auto|sandbox|safe>\n"
            "  agy-model <id> | agy-agent <name> | agy-project <name> | agy-resume <on|off>\n"
            "  agy-auth <status|switch|login|logout|dismiss>\n"
            "  agy-server <status|start|stop|restart> | agy-hub | agy-agentview\n"
            "  agy-plugins | agy-plugin-toggle <name> <on|off> | agy-convs | agy-compact\n"
            "  mcp [list | toggle <name> <on|off>]\n"
            "  media <play|pause|next|prev|stop|cycle|mute|mic-mute|vol N|mic N>\n"
            "  device <wifi on|off | bt on|off | brightness N | power PROFILE | mission ID | refresh>\n"
            "  voice <status|on|off|trigger|chime|stop-speaking|storage|clear-cache|clear-whisper|say TEXTO...>\n"
            "  kde <status|refresh|desktop-next|desktop-prev|show-desktop|capture [region|active|fullscreen]>\n"
            "  palette                         Abre o cierra la paleta Ctrl+K\n"
            "  app <list|launch ID_O_BINARIO>"
        )
        return 0

    cmd = argv[1]
    args = argv[2:]

    if cmd in (
        "ping", "status", "selftest", "show", "hide", "toggle", "quit", "reload",
        "clear-logs", "clipboard", "palette", "agy-new", "agy-kill", "agy-plugins", "agy-convs",
        "agy-compact", "agy-hub", "agy-agentview",
    ):
        return _print(send_cmd({"cmd": cmd}, timeout_ms=10000 if cmd == "selftest" else 5000))

    if cmd in ("tab", "module", "pin", "agy-mode", "agy-perm", "agy-model", "agy-agent", "agy-project", "agy-resume", "agy-auto") and args:
        return _print(send_cmd({"cmd": cmd, "value": args[0]}))

    if cmd == "snapshot":
        default_path = str(Path(__file__).resolve().parent / "logs" / "snapshot.png")
        return _print(send_cmd({"cmd": "snapshot", "path": args[0] if args else default_path}, timeout_ms=8000))

    if cmd == "logs":
        limit = 40
        level = "ALL"
        follow = False
        i = 0
        while i < len(args):
            if args[i] == "--limit" and i + 1 < len(args):
                try:
                    limit = int(args[i + 1])
                except ValueError:
                    print(f"--limit inválido: {args[i + 1]}", file=sys.stderr)
                    return 2
                i += 2
            elif args[i] == "--level" and i + 1 < len(args):
                level = args[i + 1]
                i += 2
            elif args[i] in ("--follow", "-f"):
                follow = True
                i += 1
            else:
                i += 1
        return _follow_logs(level) if follow else _print(send_cmd({"cmd": "logs", "limit": limit, "level": level}))

    if cmd == "agy" and args:
        force = False
        if args[0] == "--force":
            force = True
            args = args[1:]
        if args:
            return _print(send_cmd({"cmd": "agy", "prompt": " ".join(args), "force": force}))

    if cmd == "agy-auth":
        return _print(send_cmd({"cmd": "agy-auth", "action": args[0] if args else "status"}, timeout_ms=10000))

    if cmd == "agy-server":
        return _print(send_cmd({"cmd": "agy-server", "action": args[0] if args else "status"}))

    if cmd == "agy-plugin-toggle" and len(args) >= 2:
        return _print(send_cmd({"cmd": "agy-plugin-toggle", "name": args[0], "enable": args[1].lower() in ("on", "true", "1", "yes")}))

    if cmd == "mcp":
        if not args or args[0] == "list":
            return _print(send_cmd({"cmd": "mcp", "action": "list"}))
        if args[0] == "toggle" and len(args) >= 3:
            return _print(send_cmd({"cmd": "mcp", "action": "toggle", "name": args[1], "enable": args[2].lower() in ("on", "true", "1", "yes")}))

    if cmd == "media" and args:
        payload = {"cmd": "media", "action": args[0]}
        if len(args) >= 2:
            payload["value"] = args[1]
        return _print(send_cmd(payload))

    if cmd == "device" and args:
        payload = {"cmd": "device", "action": args[0]}
        if len(args) >= 2:
            payload["value"] = args[1]
        return _print(send_cmd(payload, timeout_ms=8000))

    if cmd == "voice":
        action = args[0] if args else "status"
        payload = {"cmd": "voice", "action": action}
        if action == "say" and len(args) >= 2:
            payload["text"] = " ".join(args[1:])
        return _print(send_cmd(payload, timeout_ms=8000))

    if cmd == "kde":
        action = args[0] if args else "status"
        payload = {"cmd": "kde", "action": action}
        if action == "capture" and len(args) >= 2:
            payload["mode"] = args[1]
        if action == "capture" and "--analyze" in args:
            payload["analyze"] = True
        return _print(send_cmd(payload, timeout_ms=8000))

    if cmd == "app":
        action = args[0] if args else "list"
        payload = {"cmd": "app", "action": action}
        if len(args) >= 2:
            payload["target"] = args[1]
        return _print(send_cmd(payload, timeout_ms=5000))

    print(f"Comando inválido o argumentos incompletos: {' '.join(argv[1:])}", file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
