"""Unit tests for voice_router phonetic matching, .desktop routing, and instant local queries."""

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from backend.voice_router import (
    build_wake_grammar,
    detect_wake_word,
    match_wake_grammar,
    normalize_text,
    phonetic_key,
    route_command,
)


class VoiceRouterTests(unittest.TestCase):
    def setUp(self) -> None:
        self.favorites = [
            {"id": "obsidian", "name": "Obsidian", "available": True},
            {"id": "vscode", "name": "VS Code", "available": True},
        ]
        self.system_apps = [
            {"desktopId": "org.gimp.GIMP", "name": "GNU Image Manipulation Program", "command": ["gimp"]},
            {"desktopId": "org.inkscape.Inkscape", "name": "Inkscape", "command": ["inkscape"]},
            {"desktopId": "org.kde.krita", "name": "Krita", "command": ["krita"]},
            {"desktopId": "org.kde.plasmashell", "name": "Plasma", "command": ["plasmashell"]},
            {"desktopId": "libreoffice-calc", "name": "LibreOffice Calc", "command": ["libreoffice", "--calc"]},
        ]

    def test_phonetic_key_normalizes_xisqua(self) -> None:
        self.assertEqual(phonetic_key("Xisqua"), phonetic_key("Shiscua"))
        self.assertEqual(phonetic_key("Xisqua"), phonetic_key("Chiscua"))
        self.assertEqual(normalize_text("¡Hola, Cúcuta!"), "hola cucuta")

    def test_wake_grammar_and_detection(self) -> None:
        phrases = ["hola is cua", "hola chis cua", "hola chispa"]
        grammar = build_wake_grammar("Xisqua", phrases, ["hola", "oye"])
        self.assertIn("[unk]", grammar)
        self.assertTrue(match_wake_grammar("hola chis cua", phrases, "Xisqua"))
        self.assertFalse(match_wake_grammar("[unk]", phrases, "Xisqua"))
        matched, trailing = detect_wake_word("hola shis cua abre firefox", "Xisqua", ["chiscua"])
        self.assertTrue(matched)
        self.assertEqual(trailing, "abre firefox")

    def test_dynamic_system_app_open_and_close(self) -> None:
        res_open = route_command("abre inkscape", apps=self.favorites, system_apps=self.system_apps)
        self.assertEqual(res_open["kind"], "local")
        self.assertEqual(res_open["action"], "launch_desktop")
        self.assertEqual(res_open["value"], "org.inkscape.Inkscape")

        res_fuzzy = route_command("abre kritaa", apps=self.favorites, system_apps=self.system_apps)
        self.assertEqual(res_fuzzy["action"], "launch_desktop")
        self.assertEqual(res_fuzzy["value"], "org.kde.krita")

        res_close = route_command("cierra inkscape", apps=self.favorites, system_apps=self.system_apps)
        self.assertEqual(res_close["action"], "close_desktop")
        self.assertEqual(res_close["value"], "inkscape")

    def test_protected_system_app_never_closed(self) -> None:
        res = route_command("cierra plasma", apps=self.favorites, system_apps=self.system_apps)
        self.assertNotEqual(res.get("action"), "close_desktop")

    def test_instant_local_queries(self) -> None:
        r_time = route_command("¿qué hora es?")
        self.assertEqual(r_time["action"], "speak_status")
        self.assertEqual(r_time["value"], "time")

        r_date = route_command("dime la fecha de hoy")
        self.assertEqual(r_date["value"], "date")

        r_disk = route_command("¿cuánto espacio libre tengo?")
        self.assertEqual(r_disk["value"], "disk")

        r_weather = route_command("dime la hora actual y el clima en Cúcuta", default_city="Bucaramanga")
        self.assertEqual(r_weather["action"], "speak_weather")
        self.assertEqual(r_weather["value"], "Cúcuta")
        self.assertTrue(r_weather["includeTime"])

        r_weather_default = route_command("cómo está el clima", default_city="Bucaramanga")
        self.assertEqual(r_weather_default["action"], "speak_weather")
        self.assertEqual(r_weather_default["value"], "Bucaramanga")

    def test_hud_navigation_and_kde_actions(self) -> None:
        self.assertEqual(route_command("abre agy bridge")["value"], 1)
        self.assertEqual(route_command("abre mcp")["value"], 1)
        self.assertEqual(route_command("abre sistema")["value"], 2)
        self.assertEqual(route_command("abre debug")["value"], 3)
        self.assertEqual(route_command("abre voz")["value"], 4)
        self.assertEqual(route_command("analiza la pantalla")["action"], "kde_capture_analyze")
        self.assertEqual(route_command("siguiente escritorio")["action"], "kde_desktop_next")

    def test_cancel_and_silence(self) -> None:
        self.assertEqual(route_command("silencio")["kind"], "cancel")
        self.assertEqual(route_command("silencio")["reply"], "")
        self.assertEqual(route_command("cancela")["kind"], "cancel")


if __name__ == "__main__":
    unittest.main()
