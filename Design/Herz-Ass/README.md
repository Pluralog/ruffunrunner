# Herz-Ass – iOS App-Icon

Übergabepaket für das neue App-Icon von Ruff un Runner. Es löst das Icon „Herz Zehn“ (`Design/Herz-Zehn`) ab.

Motiv: das Herz-Ass aus dem neuen Kartenset „Edelsteine“, leicht gedreht auf gelbem Grund (`#FDBE21`). Die Karte hat eine große „A“ oben links, darunter ein kleines und unten rechts ein großes facettiertes Herz, dazu die Kartenfläche mit vier Elfenbein-Facetten. Das „A“ ist als Pfad eingebettet, es braucht keine Schrift. Die Entwürfe liegen auf dem Design-Canvas im Abschnitt „App-Icon“: https://claude.ai/artifact/38uhDhuHXf8CP8EztF2X6e

## Inhalt

| Pfad | Zweck |
|---|---|
| `AppIcon.appiconset/` | Icon-Set für den Asset-Katalog: ein Bild 1024 × 1024 („Single Size“), dazu Varianten für dunkles und getöntes Erscheinungsbild |
| `AppIcon-1024.png` | Master-Bild 1024 × 1024 (App Store, Website) |
| `AppIcon-1024-dark.png` | dunkle Variante: Karte auf fast schwarzem Grund mit gelbem Schein |
| `AppIcon-1024-tinted.png` | getönte Variante: Graustufen, das System färbt nach Wahl der Nutzer:innen ein |
| `IconComposer-Ebenen/` | Ebenen für ein Liquid-Glass-Icon unter iOS 26: `background` und `card` als SVG und PNG |
| `Quelle/` | `build.py` und die erzeugten SVGs |

Das Bild ist **randlos und quadratisch**, weil iOS die abgerundeten Ecken selbst zuschneidet. Alle drei App-Icon-PNGs sind deckend, ohne Alphakanal, wie es der App Store verlangt. Die Karte liegt vollständig innerhalb der Eckmaske. Die Schatten sind als Verläufe gezeichnet, ohne SVG-Filter.

## Einbindung in Xcode

1. Den Ordner `RuffUnRunner/Assets.xcassets/AppIcon.appiconset` durch `AppIcon.appiconset` aus diesem Paket ersetzen.
2. Prüfen, dass im Target unter *Build Settings* `ASSETCATALOG_COMPILER_APPICON_NAME` = `AppIcon` gesetzt ist (Standard).
3. Clean Build (⇧⌘K) und neu bauen.

Die Varianten „Dark“ und „Tinted“ nutzt das System ab iOS 18; ältere Versionen zeigen das Standardbild.

### Optional: Liquid-Glass-Icon für iOS 26

1. In Apples **Icon Composer** ein neues Icon anlegen, `IconComposer-Ebenen/background.svg` als Hintergrund und `IconComposer-Ebenen/card.svg` als Vordergrund-Ebene einfügen.
2. Als `AppIcon.icon` speichern und in den **Projekt-Navigator** von Xcode ziehen (nicht in den Asset-Katalog).

## Neu erzeugen

```bash
cd Quelle
pip install cairosvg fonttools
# Schriftpfad zu Inter Display ExtraBold angeben (macOS z. B. ~/Library/Fonts/InterDisplay-ExtraBold.otf)
INTER_FONT=~/Library/Fonts/InterDisplay-ExtraBold.otf python3 build.py herzass_ios
```

Das schreibt `AppIcon.svg`, `AppIcon-dark.svg`, `layer-background.svg` und `layer-card.svg` nach `herzass_ios/`. Die PNGs entstehen mit `cairosvg` (1024 px). Die getönte Variante ist die dunkle Variante in Graustufen mit automatischem Kontrast.

## Farben

| Rolle | Wert |
|---|---|
| Hintergrund hell | Verlauf `#FFCB45` → `#FDBE21` → `#F2A60F`, heller Schein `#FFF4C8` hinter der Karte |
| Hintergrund dunkel | Verlauf `#2A2620` → `#0E0D0B`, Schein in `#FDBE21` |
| Schatten der Karte | weicher Verlauf nach unten rechts, `#7A4A00` (hell) bzw. Schwarz (dunkel) |
| Karte | Facetten `#FFFFFF`, `#FAF8F4`, `#F4F0E9`, `#ECE6DD`, Rand `#C9A25A` 40 % |
| Herzen | Rubin `#F0605A` … `#CB2C30` … `#621015` |
| „A“ | `#B8202A`, Inter Display ExtraBold |
