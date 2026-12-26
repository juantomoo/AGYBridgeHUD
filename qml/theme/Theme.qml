pragma Singleton
import QtQuick

QtObject {
    // Exact palette tokens from /home/juan/.local/share/color-schemes/GothZen.colors
    // "Interfaz Etérea: Minimalismo Zen + Goth Solarpunk Madrugada"
    readonly property color voidBg:        "#0F0F0F"  // View BackgroundNormal (15,15,15)
    readonly property color deepBg:        "#111312"  // Recessed rail / console well
    readonly property color windowBg:      "#141414"  // Window BackgroundNormal (20,20,20)
    readonly property color panelBg:       "#171918"  // Window Alternate (25,25,25) subtle moss
    readonly property color surface:       "#1E2321"  // Button BackgroundNormal (30,35,33)
    readonly property color surfaceAlt:    "#232826"  // Button BackgroundAlternate (35,40,38)
    readonly property color border:        "#282D2B"  // Complementary Normal (40,45,43)
    readonly property color borderStrong:  "#2D3230"  // Complementary Alternate (45,50,48)
    readonly property color hairline:      "#3A423E"  // Subtle Silo precision hairline

    // Primary GothZen dawn-solarpunk jade accents
    readonly property color jade:          "#446960"  // Selection / Focus (68,105,96)
    readonly property color jadeHover:     "#50786E"  // Selection Alternate (80,120,110)
    readonly property color jadeLink:      "#449678"  // ForegroundLink (68,150,120)
    readonly property color jadeGlow:      "#64B496"  // Selection ForegroundLink (100,180,150)
    readonly property color jadeSoft:      "#84C4AA"  // Soft phosphor highlight for cryo readouts
    readonly property color sageMuted:     "#64826E"  // ForegroundVisited (100,130,110)

    // Neutral bone-sage typography scale (zero harsh glare)
    readonly property color text:          "#C8CDC8"  // ForegroundNormal (200,205,200)
    readonly property color textBright:    "#DFE4DF"  // High-contrast display readout
    readonly property color textSoft:      "#B4BEB9"  // Button ForegroundNormal (180,190,185)
    readonly property color textMuted:     "#8C9691"  // Button ForegroundInactive (140,150,145)
    readonly property color textDim:       "#787D78"  // ForegroundInactive (120,125,120)
    readonly property color textInvert:    "#0F0F0F"  // Ink on solid inverted Silo blocks

    // Semantic indicators (GothZen + Silo amber targeting accent)
    readonly property color ok:            "#50B464"  // ForegroundPositive (80,180,100)
    readonly property color okBright:      "#64C878"  // Selection Positive (100,200,120)
    readonly property color warn:          "#DCB450"  // ForegroundNeutral (220,180,80)
    readonly property color warnBright:    "#FFC864"  // Selection Neutral (255,200,100)
    readonly property color err:           "#DC5050"  // ForegroundNegative (220,80,80)
    readonly property color errBright:     "#FF6464"  // Selection Negative (255,100,100)

    // Soft tinted well backgrounds for semantic banners/rows
    readonly property color okWell:        "#141F17"
    readonly property color warnWell:      "#211C10"
    readonly property color errWell:       "#241313"
    readonly property color jadeWell:      "#15211D"

    // Installed fonts on system (verified via fc-list)
    readonly property string fontDisplay:  "Exo 2"
    readonly property string fontMono:     "JetBrains Mono"
    readonly property string fontBody:     "Noto Sans"

    // Helper: gently tints legacy per-item hex accents into calm GothZen hues when rendering badges
    function calmAccent(hex) {
        if (!hex) return jadeGlow
        var s = String(hex).toUpperCase()
        if (s === "#F43F5E" || s === "#FB7185" || s === "#EF4444") return err
        if (s === "#F59E0B" || s === "#FBBF24" || s === "#FDE68A") return warn
        if (s === "#10B981") return ok
        if (s === "#22D3EE" || s === "#38BDF8") return jadeGlow
        if (s === "#818CF8" || s === "#A78BFA" || s === "#F472B6") return sageMuted
        return hex
    }
}
