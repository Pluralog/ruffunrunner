# Herz Zehn – iOS App-Icon

Übergabepaket für die Einbindung des App-Icons in eine iOS-/iPadOS-App. Motiv: leicht gedrehte Spielkarte Herz Zehn auf gelbem Grund (`#FDBE21`), Karte und Herzen facettiert. Zehn Herzen im klassischen Kartenbild, Eckzeichen „10“ als Pfade eingebettet (keine Schrift nötig).

## Inhalt

| Pfad | Zweck |
|---|---|
| `AppIcon.appiconset/` | Icon-Set für den Asset-Katalog: ein Bild 1024 × 1024 („Single Size“), dazu Varianten für dunkles und getöntes Erscheinungsbild |
| `AppIcon-1024.png` | Master-Bild 1024 × 1024 (App Store, Website) |
| `IconComposer-Ebenen/` | Ebenen für ein Liquid-Glass-Icon unter iOS 26: `background` + `card` als SVG und PNG |
| `Quelle/` | SVG-Quellen und `build.py` zum Neuerzeugen |

Anders als beim macOS-Icon ist das Bild **randlos und quadratisch**: iOS schneidet die abgerundeten Ecken selbst zu. Alle PNGs sind deckend (ohne Alphakanal), wie es der App Store für das Haupt-Icon verlangt. Die Karte liegt vollständig innerhalb der Eckmaske.

| Datei | Erscheinungsbild |
|---|---|
| `AppIcon-1024.png` | Standard (hell): Karte auf Gelb |
| `AppIcon-1024-dark.png` | Dunkel: Karte auf fast schwarzem Grund mit gelbem Schein |
| `AppIcon-1024-tinted.png` | Getönt: Graustufen, das System färbt nach Nutzerwahl ein |

## Einbindung in Xcode

1. Bestehendes `AppIcon.appiconset` in `Assets.xcassets` löschen und den Ordner aus diesem Paket dort einfügen.
2. Prüfen, dass im Target unter *Build Settings* `ASSETCATALOG_COMPILER_APPICON_NAME` = `AppIcon` gesetzt ist (Standard).
3. Clean Build (⇧⌘K) und neu bauen.

Das Single-Size-Format (ein 1024er-Bild, Xcode erzeugt alle Größen) gibt es ab Xcode 14. Die Varianten „Dark“ und „Tinted“ nutzt das System ab iOS 18; ältere iOS-Versionen zeigen das Standardbild. Wer sie nicht will, entfernt die beiden Einträge aus `Contents.json` und die zugehörigen PNGs.

### Optional: Liquid-Glass-Icon für iOS 26

Die `.icon`-Datei entsteht in Apples **Icon Composer** (grafisches Werkzeug, nur auf dem Mac):

1. Neues Icon anlegen, `IconComposer-Ebenen/background.svg` als Hintergrund und `IconComposer-Ebenen/card.svg` als Vordergrund-Ebene einfügen.
2. Als `AppIcon.icon` speichern und in den **Projekt-Navigator** von Xcode ziehen (nicht in den Asset-Katalog).

Ohne diesen Schritt nutzt die App das Asset-Katalog-Icon.

## Neu erzeugen

```bash
cd Quelle
pip install cairosvg fonttools
python3 build.py   # schreibt die SVGs nach ./herz10_ios/ (braucht Inter Display Bold, Pfad in glyph.py)
```

## Farben

| Rolle | Wert |
|---|---|
| Hintergrund hell | Verlauf `#FFCB45` → `#FDBE21` → `#F2A60F`, heller Schein hinter der Karte |
| Hintergrund dunkel | Verlauf `#2A2620` → `#0E0D0B`, Schein in `#FDBE21` |
| Karte | Facetten `#FFFFFF`, `#FAF8F4`, `#F4F0E9`, `#ECE6DD` |
| Herzen / „10“ | `#F0605A` … `#CB2C30` … `#621015`, Ziffern `#B8202A` |
