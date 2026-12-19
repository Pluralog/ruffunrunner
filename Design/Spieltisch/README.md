# Spieltisch – Neugestaltung „Edelstein“ (Entwurf C3)

Übergabe für die Umsetzung der Spielansicht in Ruff un Runner. Die Spiellogik bleibt unverändert, neu sind Anordnung und Gestaltung des Tisches.

**Inhalt dieses Ordners**

| Pfad | Zweck |
|---|---|
| `README.md` | diese Spezifikation |
| `Vorschau/` | Bilder der maßgeblichen Entwürfe (1×, Referenz für Aufbau und Wirkung) |
| `Assets/Spieltisch.xcassets` | Farbsymbole, Kartenfläche, sechs Spielersteine als Vektor-SVG, fertig für Xcode |
| `Assets/SVG/` | dieselben Dateien lose, z. B. für andere Werkzeuge |
| `GemTableTheme.swift` | Vorschlag für Farben, Steine, Schatten, Stich-Punkt und Hintergrund in SwiftUI (nicht kompiliert, nicht getestet) |
| `Quelle/` | Python-Skripte, mit denen Symbole und Steine erzeugt wurden |

**Design-Canvas (freigegeben):** [Ruff un Runner – Spieltisch Neuentwurf](https://claude.ai/artifact/38uhDhuHXf8CP8EztF2X6e)
Er enthält alle Artboards, auch die verworfenen Richtungen. Maßgeblich sind die Abschnitte „C3 · Hochformat“ und „C3 · Natürliche Steine für bis zu sechs Personen“, außerdem „C3 · Licht von oben links“. Das Board „Bausteine & Legende“ erklärt die Logik, aber noch im alten Look. Der Link ist für das Team freigegeben. Größere Exporte gibt es dort unter Teilen › Exportieren.

---

## 1. Ziele und Grundregeln

Das Problem der bisherigen Ansicht: Man sah schlecht, wer spielt, wer Stiche gemacht hat und wie viel angesagt ist. Daraus folgen diese Regeln:

1. **Jede Person hat einen festen Platz am Tisch.** Du sitzt immer unten, die anderen im Uhrzeigersinn auf einem Bogen darüber. Die Reihenfolge am Tisch ist die Spielreihenfolge.
2. **Eine gespielte Karte liegt vor dem Platz der Person, die sie gespielt hat.** Leere Plätze sind gestrichelt. So sieht man ohne Text, wer schon gespielt hat und wer noch fehlt.
3. **Stiche gegen Ansage zeigt ein Stich-Meter.** Pro angesagtem Stich gibt es einen Punkt (runder Standardstein), jeder gemachte Stich füllt einen. Daneben steht `gemacht / angesagt`. Das ersetzt das missverständliche „0 von 2“.
4. **Jede Information hat genau einen Ort und eine Form.** Runde, Trumpf und Ansage-Bilanz stehen in der Info-Leiste, dein Stand in der Du-Leiste, die Aufforderung in der Statuszeile.
5. **Gelb (`accent`) heißt „du“ oder „jetzt wichtig“:** am Zug, führende Karte, deine Auswahl. Sonst wird Gelb nicht verwendet.
6. **Jede Person hat einen eigenen Stein.** Die Steine unterscheiden sich in Farbe *und* Form, damit sie auch bei Farbsehschwäche unterscheidbar bleiben.

---

## 2. Design-Tokens

Werte stehen in `GemTableTheme.swift`. Die Schrift im Entwurf ist Inter; in der App bitte die Systemschrift (SF Pro, `design: .default`) verwenden, nicht `.rounded`.

### Farben

| Token | Wert | Verwendung |
|---|---|---|
| `GemTable.backgroundTop` / `backgroundBottom` | `#23181A` → `#0B0708` | senkrechter Verlauf |
| `GemTable.keyLight` | `#FDD678`, 22 % im Zentrum | weiches Licht oben links (Radialverlauf) |
| `GemTable.rimLight` | `#CB2C30`, 30 % im Zentrum | Rubin-Glimmen unten rechts |
| `GemTable.text` | `#F4EFE6` | Text |
| `GemTable.textSecondary` | `#F4EFE6` 62 % | Untertitel, Beschriftungen |
| `GemTable.hairline` | Weiß 8 % | Linien der Info-Leiste, Tischring (7 %) |
| `GemTable.controlBorder` / `controlFill` | Weiß 14 % / 3 % | runde Knöpfe, Zahlenknöpfe |
| `GemTable.accent` | `#FDBE21` | du, am Zug, führt, Auswahl, „1 Stich übrig“ |
| `GemTable.onAccent` | `#1F1D1A` | Text auf Gelb |
| `GemTable.success` | `#7FE0B2` | Ansage erfüllt, NULL |
| `GemTable.danger` | `#FF8A80` | überzogen, „Stich fehlt“ |

### Typografie (SF Pro)

| Stil | Größe / Gewicht | Beispiel |
|---|---|---|
| Titel Kopfzeile | 18 / heavy | „Runde 8 / 16“ |
| Statuszeile | 22 / heavy, `accent` | „Du bist dran“ |
| Panel-Titel | 22 / heavy | „Deine Ansage“ |
| Zahl Du-Leiste | 28 / heavy | „0“ (dahinter „/ 2“ in 16 / bold, sekundär) |
| Name am Platz | 15 / bold (quer 14) | „Jakob“ |
| Bilanz | 15 / heavy + 12 / bold farbig | „7 / 8 angesagt“ · „1 Stich übrig“ |
| Meter-Zahl | 12 / bold | „1 / 2“ |
| Beschriftung | 11–12 / semibold, sekundär | „Trumpf“, „Stich 2 von 8“ |
| Plakette | 10 / heavy auf `accent` | „gibt“ |
| NULL-Plakette | 9 / heavy, Laufweite +4 %, Rahmen `success` 1,2 pt | „NULL“ |

### Formen und Abstände

- Seitenrand 16 pt (hoch) bzw. 48 pt sichere Fläche (quer).
- Runde Knöpfe 44 × 44 pt, Rahmen 1,5 pt `controlBorder`, Füllung `controlFill`.
- Zahlenknöpfe Ansage: Höhe 52, Radius 16, Raster 4 Spalten, Abstand 10.
- Hauptknopf: Kapsel, Höhe 52, `accent`, Text 18 / heavy `onAccent`.
- Du-Leiste: Radius 20 (hoch) bzw. 18 (quer), Rahmen 1,5 pt `accent` 60 %, Füllung `accent` 5 %.
- Kartenplatz: gestrichelter Rahmen 1,5 pt in der Steinfarbe der Person bei 50 %, Radius 6.
- **Keine grauen Kästen.** Flächen entstehen nur durch Licht, Haarlinien und farbige Schatten.

### Farbige Schatten („Licht von oben links“)

Das Licht kommt immer von oben links, Schatten fallen nach unten rechts und sind in der Steinfarbe getönt.

| Element | Schatten |
|---|---|
| Stein am Platz | Steinfarbe 60 %, x 5, y 7, Radius 3 (Blur 6) |
| Gespielte Karte | Steinfarbe der Person 42 %, x 12, y 16, Blur 22 · dazu Schwarz 45 %, x 4, y 6, Blur 8 |
| Handkarten | wie gespielte Karte, Steinfarbe des eigenen Steins |
| Du-Leiste | Bernstein 20 %, x 10, y 14, Blur 26 |
| Gelber Hauptknopf, Auswahl | Bernstein 30 %, x 8, y 12, Blur 22 |

---

## 3. Steine der Mitspieler

Sechs Steine für 3 bis 6 Personen (`RuleSet.playerRange = 3...6`). Die Reihenfolge entspricht `Theme.avatarColors`, damit der bestehende `colorIndex` weiter gilt.

| Index | Stein | Form | Asset | Kernfarbe (Schatten) | Ersetzt Avatarfarbe |
|---|---|---|---|---|---|
| 0 | Bernstein | glatter Tropfen | `StoneAmber` | `rgb(245,140,20)` | Orange `#F08A4B` |
| 1 | Saphir | runder Geröllstein | `StoneSapphire` | `rgb(40,90,230)` | Indigo `#7B8CDE` |
| 2 | Aquamarin | kurzes Prisma, oben und unten abgekantet | `StoneAquamarine` | `rgb(20,200,230)` | Teal `#4FC1B9` |
| 3 | Rubin | flacher sechseckiger Tafelkristall | `StoneRuby` | `rgb(225,25,60)` | Pink `#E5679B` |
| 4 | Amethyst | Druse aus drei Spitzen | `StoneAmethyst` | `rgb(160,70,220)` | Lila `#A77BD8` |
| 5 | Smaragd | kantiger Rohbrocken | `StoneEmerald` | `rgb(20,190,90)` | Grün `#8BBF5A` |

- Die Steine sind natürliche Wuchsformen, nicht geschliffen, ohne Buchstaben.
- Größe am Platz: 44 pt (hoch), 42 pt (quer, 4 Personen), 34 pt (quer, 6 Personen), 38–40 pt in der Du-Leiste.
- Avatare mit Initialen entfallen am Tisch. In Listen (Punkteblock, Endstand) bitte ebenfalls den Stein zeigen.

### Stich-Punkt (Standardstein)

Rund, 12 Facetten, achteckige glänzende Tafel, in der Farbe des Spielersteins; Umsetzung siehe `GemPip`.

| Zustand | Darstellung |
|---|---|
| offen | dunkler Onyx-Stein |
| gemacht | Stein in Spielerfarbe |
| erfüllt (gemacht = angesagt) | Steine bleiben in Spielerfarbe, Zahl `success` |
| überzogen | überzählige Punkte als Onyx mit 1,5 pt Ring `danger`, Zahl `danger` |
| Null angesagt | NULL-Plakette, Zahl „0 / 0“ in `success`; bei einem Stich ein Onyx-Punkt mit rotem Ring |

Größe: 11 pt am Platz, 12 pt (quer) bzw. 14 pt (hoch) in der Du-Leiste, Abstand 3–4 pt.

---

## 4. Karten: Kartenset „Edelsteine“

Kartenset passend zur Herz-Zehn im App-Icon. Es gibt es zweifarbig (Standard) und bunt, dazu kommen zwei flache „Basic“-Sets (siehe Abschnitt 13). Diese Tabelle beschreibt „Edelsteine Bunt“. Maße relativ zur Kartenbreite `w`, Seitenverhältnis 1 : 1,42; sie gelten für alle vier Sets.

| Teil | Angabe |
|---|---|
| Fläche | Asset `CardFaceGem` auf die Karte gestreckt (vier Elfenbein-Facetten mit Glanz) |
| Ecke | Radius 0,10 w, Rand 1 pt `#C9A25A` 35 % |
| Rang | 0,32 w, heavy, Laufweite −4 %, oben 0,07 w, links 0,10 w, Farbe je Farbe (s. u.) |
| kleines Symbol | 0,24 w bei (0,10 w; 0,44 w) |
| großes Symbol | 0,54 w, rechts 0,07 w, unten 0,08 w |
| Farbsymbole | Assets `SuitHearts`, `SuitDiamonds`, `SuitSpades`, `SuitClubs` (facettiert) |
| Rangfarben | Herz `#B8202A` · Karo `#B9520C` · Pik `#0F5E34` · Kreuz `#24201C` |
| Trumpf | gelbes Dreieck oben rechts, Kantenlänge 0,30 w, drei Facettenbänder `#FFE7A0` / `#FDBE21` / `#D89A0C` |
| führt den Stich | 2 pt Umrandung `accent`, darüber das Wort „führt“ (11 / heavy, `accent`) |
| nicht spielbar | `brightness(0.42)` und `saturation(0.6)`, 20 pt tiefer als spielbare Karten |

Kartengrößen: Hand 74 pt (hoch, Versatz 42) bzw. 66 pt (quer, Versatz 50); Tisch 60 pt (hoch), 50 pt (quer, 4 Personen), 40 pt (quer, 6 Personen).
Die leichte Fächerung der Karten, wie sie jetzt ist soll erhalten bleiben!

---

## 5. Aufbau Hochformat (iPhone, 390 × 844 pt)

Siehe `Vorschau/01-Hochformat-Ansage.png` und `02-Hochformat-Stich-laeuft.png`. Die y-Werte sind ab Oberkante des Bildschirms gemessen; oben liegt die Safe Area.

| Bereich | Lage | Inhalt |
|---|---|---|
| Kopfzeile | y 50, Höhe 44 | Zurück · Titel „Runde 8 / 16“ + „Stich 2 von 8“ bzw. „Ansage“ · Gespielte Stiche · Punkteblock |
| Info-Leiste | y 108, Höhe 52, Haarlinien oben und unten, 3 gleiche Spalten | Berg · Trumpf · Bilanz |
| Tisch | y 180–528 | Ring (Ellipse 310 × 270 bei x 40, y 250, Haarlinie 7 %), Plätze, Kartenplätze |
| Statuszeile | y 540 | z. B. „Du bist dran“ / „Herz bedienen · 3 Karten spielbar“ |
| Hand | y 606 (spielbar) / 626 (gesperrt) | 7 Karten à 74 pt, Versatz 42, zentriert |
| Du-Leiste | y 744, Höhe 62 | Stein · „Du“ + Stich-Meter · rechts „0 / 2“ + „noch 2 Stiche“ |

**Berg (Rundenfortschritt):** 16 Balken, 6 pt breit, Abstand 2, Höhe `Karten × 3 + 2` pt, oben gerundet. Gespielte Runden Text 55 %, aktuelle Runde `accent`, kommende Text 16 %. Darunter „8 Karten“ (11 / bold, sekundär). Eine eigene Zeile „8 Karten“ links gibt es nicht mehr.

**Bilanz:** „Summe / Karten angesagt“. Darunter:

| Fall | Text | Farbe |
|---|---|---|
| Summe < Karten | „1 Stich übrig“, „2 Stiche übrig“ | `accent` |
| Summe > Karten | „1 Stich fehlt“, „2 Stiche fehlen“ | `danger` |
| während der Ansage | „3 sagen noch an“ | sekundär |

**Plätze (4 Personen, hoch):** Breite 96, zentriert gestapelt: Stein 44 · Name · Meter-Zeile. Gegenüber x 147 / y 184, links x 0 / y 348, rechts x 294 / y 348. Kartenplätze 60 × 85: oben (165, 282), links (98, 360), rechts (232, 360), du (165, 436). Bei 3, 5 oder 6 Personen gilt die Bogenregel aus Abschnitt 7.

---

## 6. Aufbau Querformat (iPhone, 844 × 390 pt)

Siehe `Vorschau/03-Querformat-4-Spieler.png` und `04-Querformat-6-Spieler.png`.

| Bereich | Lage |
|---|---|
| Linke Spalte | x 48, Breite 156: Knöpfe (y 14), darunter Runde, Berg, Haarlinie, Trumpf, Bilanz (ab y 76) |
| Du-Box | links unten, x 48 / y 270, Breite 156: Stein 38, „Du“, Meter, „0 / 2“, darunter „Du bist dran“ (15 / heavy, `accent`) und Hinweis |
| Tisch | x 216 bis 796 (rechter Safe-Area-Rand), y 0 bis 240 |
| Hand | 7 Karten à 66 pt, Versatz 50, ab x 323, y 246 (spielbar) / 262 (gesperrt) |

Im Querformat entfällt die eigene Statuszeile: „Du bist dran“ steht in der Du-Box, „X nimmt den Stich“ über dem Tisch.

---

## 7. Plätze für 3 bis 6 Personen

Du sitzt immer unten. Die anderen verteilen sich gleichmäßig auf dem oberen Bogen einer Ellipse um die Tischmitte, im Uhrzeigersinn ab links. Die Karten liegen auf einer inneren Ellipse auf dem jeweils gleichen Winkel, also direkt vor dem Platz.

| Mitspieler (ohne dich) | Winkel (0° = rechts, 90° = oben) |
|---|---|
| 2 | 150°, 30° |
| 3 | 180°, 90°, 0° |
| 4 | 180°, 120°, 60°, 0° |
| 5 | 180°, 135°, 90°, 45°, 0° |

Referenz Querformat mit 6 Personen (Mitte x 506, y 162): Plätze auf rx 245 / ry 125, Karten (40 pt) auf rx 135 / ry 60. Alle Plätze haben dieselbe senkrechte Form (Breite 90, Stein 34), es gibt keine Sonderform. Die Tischmitte kann einen Ring (Haarlinie 7 %) bekommen, der die Kartenplätze verbindet.

Bei 6 Personen auf dem iPhone im Hochformat wird es eng. Dort Stein 36 pt, Tischkarten 48 pt und Namen 13 pt; den Bogen auf die volle Breite (rx ≈ 170) ziehen.

---

## 8. Komponenten und Zustände

### Platz (Mitspieler)

| Zustand | Darstellung |
|---|---|
| wartet | normal |
| am Zug | Name in `accent`, weicher Schein in `accent` (25 %, Blur 12) hinter dem Stein; bei aktiver Bewegung pulsiert er langsam (1,2 s) |
| gibt (Geber) | Plakette „gibt“ oben rechts am Stein |
| Ansage-Phase, hat angesagt | helle Kapsel „sagt 2“ unter dem Namen statt des Meters |
| Ansage-Phase, noch nicht | gestrichelte Kapsel „nach dir“ / „sagt zuletzt“, Platz 60 % Deckkraft |
| nimmt den Stich | Gewinnerkarte mit `accent`-Rand, Punkt füllt sich, kurz Plakette „+1“ |
| offline / Bot denkt (online) | (neu) kleine drei Punkte unter dem Namen statt Meter, 60 % |

### Ansage-Panel (ersetzt `BidPanel`)

- Kopf: „Deine Ansage“ und rechts ein Hinweis zur Hand („4 Trümpfe · 1 Ass“).
- Am Tisch steht in der Mitte die Leiste „Stiche vergeben“: ein Segment pro Karte, bereits angesagte Stiche in der Steinfarbe der jeweiligen Person, die eigene Auswahl gelb umrandet als Vorschau, darunter „mit deiner 3: 4 von 7“.
- Zahlen 0 bis Kartenzahl im 4er-Raster. Die gewählte Zahl ist gelb gefüllt.
- **Verbotene Ansage für den Geber** (`forbiddenBidForDealer`, im Entwurf nicht gezeichnet): Zahl durchgestrichen, 35 % Deckkraft, nicht tippbar, darunter „Summe darf nicht 7 ergeben“.
- Hauptknopf: „3 Stiche ansagen“, „1 Stich ansagen“, „Null ansagen“. Erst aktiv, wenn eine Zahl gewählt ist.
- Die Hand bleibt während der Ansage sichtbar.

### Statuszeile

| Situation | Text |
|---|---|
| du bist dran, Farbe bedienen | „Du bist dran“ / „Herz bedienen · 3 Karten spielbar“ |
| du spielst aus | „Du spielst aus“ / „Alle Karten spielbar“ |
| jemand anders | „Jakob ist dran …“ (ohne `accent`, Text) |
| Stich entschieden | „Jakob nimmt den Stich“ (Name in Steinfarbe) / „Karo-Ass ist die höchste Karte“ |

### Info-Leiste, Du-Leiste und Hand

Wie in Abschnitt 5 und 6 beschrieben. Die Du-Leiste zeigt rechts „noch 2 Stiche“, „erfüllt“ (`success`) oder „1 Stich zu viel“ (`danger`). Ihr Rahmen ist `accent`, wenn du am Zug bist, sonst Haarlinie.

---

## 9. Bewegung

| Ereignis | Bewegung | Dauer / Kurve |
|---|---|---|
| Du spielst eine Karte | Karte fliegt aus der Hand auf deinen Kartenplatz (`matchedGeometryEffect`) | Feder, response 0,35, damping 0,85 |
| Mitspieler spielt | Karte kommt vom Stein des Platzes auf den Kartenplatz, wächst von 60 % auf 100 % | 0,3 s, easeOut |
| höhere Karte kommt | „führt“-Rand und Wort wechseln auf die neue Karte | 0,2 s Überblendung |
| **Stich entschieden** | Gewinnerkarte 0,6 s halten, Rand pulsiert einmal. Dann rücken alle Karten in der Tischmitte zu einem leicht gefächerten Stapel zusammen (0,25 s). **Der abgeräumte Stapel wandert zum Platz der Person, die den Stich gemacht hat**, schrumpft dabei auf Steingröße und verschwindet hinter ihrem Stein (0,45 s, easeInOut). Hast du den Stich gemacht, wandert er zur Du-Leiste bzw. Du-Box. | gesamt ca. 1,3 s |
| Punkt füllt sich | erscheint mit Skalierung 0 → 1,2 → 1, dazu kurz „+1“ am Stein | 0,3 s |
| Rundenende | Rundenübersicht blendet über dem abgedunkelten Tisch ein | 0,3 s |

**Bewegung reduzieren:** Karten fliegen nicht, sie blenden in 0,2 s ein und aus. Der Stapel verschwindet mit einer Überblendung am Platz der Person, die den Stich gemacht hat. Punkte erscheinen ohne Skalierung, nichts pulsiert.

**Haptik** (`sensoryFeedback`): leichter Impuls beim eigenen Ausspielen, Erfolg beim Erfüllen der eigenen Ansage, Warnung beim Überziehen.

---

## 10. Sonderfälle

- **Lange Namen:** eine Zeile, Breite des Platzes, mit „…“ am Ende kürzen, minimale Skalierung 0,85.
- **Blinde Runde** (`BlindHandView`): Die eigene Karte zeigt die Rückseite. Die Plätze der anderen zeigen ihre Karten wie gewohnt.
- **Null-Ansage:** Ohne Stich zeigt der Meter nur die NULL-Plakette und „0 / 0“ in `success`. Mit Stich kommt ein Onyx-Punkt mit rotem Ring dazu, die Zahl wird `danger`.
- **Trumpf wählen** (Hausregel, `TrumpChooserView`): vier große facettierte Farbsymbole (64 pt) in einer Reihe, Auswahl mit `accent`-Ring. Im Entwurf nicht gezeichnet.
- **Runde ohne Trumpf / Trumpf gelost:** Die Trumpf-Zelle zeigt „gelost“ als Beschriftung bzw. „Kein Trumpf“ ohne Symbol.
- **Online-Gäste:** Der Platz bleibt sichtbar, beim Verbindungsabbruch mit 60 % Deckkraft und „getrennt“ statt Meter.
- **Kreuz als Trumpf auf dunklem Grund** ist in kleinen Größen kontrastarm. Das Kreuz-Symbol in der Info-Leiste bitte mit 1 pt heller Kontur (Weiß 35 %) zeigen oder etwas heller einfärben.

---

## 11. Barrierefreiheit

- **VoiceOver, Platz** als ein Element: „Ida, Rubin, gibt, sagt 2, 1 Stich gemacht“. Ist die Person am Zug, kommt „am Zug“ dazu.
- **VoiceOver, Handkarte:** „Herz König, Trumpf“ bzw. „nicht spielbar“; spielbare Karten sind Knöpfe.
- **VoiceOver, Tisch:** „Stich: Ida Herz König, führt. Lio Herz Sieben.“ Neue Karten werden angesagt.
- Stich-Punkte und Steine sind dekorativ (`accessibilityHidden`), die Zahl trägt die Information.
- Die Steine unterscheiden sich in der Form, nicht nur in der Farbe. Das hilft bei Farbsehschwäche.
- Bei Dynamic Type wachsen Statuszeile, Ansage-Panel und Knöpfe mit. Namen und Meter am Tisch wachsen bis `.xLarge` mit und bleiben danach stehen (Platzgründe).
- Alle Knöpfe haben mindestens 44 × 44 pt. Icon-Knöpfe brauchen Bezeichnungen: „Zurück“, „Gespielte Stiche“, „Punkteblock“.

---

## 12. Bezug zum bestehenden Code

| Heute (`Views/Table`, `Views/Cards`) | Neu |
|---|---|
| `OpponentChip`, `DealerBadge`, `DealerTag` | Platz mit Stein, Meter und Plakette „gibt“ |
| `RoundInfoPanel`, `RoundInfoBar`, `TrumpBadge` | Info-Leiste (Berg · Trumpf · Bilanz) bzw. linke Spalte im Querformat |
| `MySeatPanel`, `MySeatBar` | Du-Leiste (hoch) / Du-Box (quer) |
| `StatusLine` | Statuszeile (Texte s. o.) |
| `HandView`, `BlindHandView` | Hand mit gesperrten, tiefer gesetzten Karten und Trumpf-Ecke |
| `BidPanel` | Ansage-Panel plus Leiste „Stiche vergeben“ am Tisch |
| `RoundSummaryView` | Rundenübersicht im neuen Look (Steine statt Avatare) |
| `CardView`, `SuitSymbol`, `CardStyle`, `CardSetID` | nur noch vier Sets (Abschnitt 13); Edelstein-Sets mit den Assets aus `Spieltisch.xcassets` |
| `TableStyle`, `AppSettings.table`, Picker „Tisch“ in `SettingsView` | entfallen; der Tisch ist immer `GemTableBackground` |
| `Theme.avatarColors` | `Gem(colorIndex:)` für Stein, Schattenfarbe und Punktfarbe |

**Einbinden der Assets:** `Assets/Spieltisch.xcassets` nach `RuffUnRunner/` kopieren. Der Ordner wird synchronisiert und automatisch aufgenommen. Alle Bilder sind SVG mit „Preserve Vector Data“; Xcode rendert sie in jeder Größe scharf. Bild im Code: `Image("StoneRuby")`, `Image(GemTable.suitImage(.hearts))`.

---

## 13. Einstellungen vereinfachen

Die Darstellungs-Einstellungen werden stark eingeschränkt. Weniger Auswahl heißt: ein durchgängiger Look, weniger Kombinationen zum Testen.

### Kartenset: nur noch vier Varianten

`CardSetID` bekommt genau diese vier Fälle. Alles andere entfällt.

| Set | Vorschlag `rawValue` | Look | Farbsymbole und Rangfarben |
|---|---|---|---|
| **Edelsteine Bunt** | `gemColor` | facettiert, Kartenfläche `CardFaceGem` (Abschnitt 4) | Herz `SuitHearts` · Karo `SuitDiamonds` · Pik `SuitSpades` · Kreuz `SuitClubs`; Rang Herz `#B8202A`, Karo `#B9520C`, Pik `#0F5E34`, Kreuz `#24201C` |
| **Edelsteine Zweifarbig** (Standard) | `gemClassic` | wie oben, nur Rot und Schwarz | Herz `SuitHearts` · Karo `SuitDiamondsRed` · Pik `SuitSpadesBlack` · Kreuz `SuitClubs`; Rang rot `#B8202A`, schwarz `#24201C` |
| **Basic Bunt** | `basicColor` | flach wie in den ersten Entwürfen (Canvas, Abschnitt „Spieltisch – Neuentwurf“): weiße Karte, Radius 0,15 w, SF Symbols `suit.*.fill`, Rang in gerundeter Schrift (heavy) | Herz `#D62839` · Karo `#E06A00` · Pik `#1D7A46` · Kreuz `#16181A`; Rang in derselben Farbe |
| **Basic Zweifarbig** | `basicClassic` | flach wie oben | Herz und Karo `#D62839`, Pik und Kreuz `#16181A` |

Für alle vier Sets gleich: Maße aus Abschnitt 4, gelbe Trumpf-Ecke, Abdunkeln gesperrter Karten, `accent`-Rand für die führende Karte, farbige Schatten des Tisches.

**Das Trumpf-Symbol folgt dem gewählten Set**, überall wo es vorkommt: Info-Leiste, Trumpf wählen, Statuszeile, Rundenübersicht.

- Edelstein-Sets: das facettierte Symbol des Sets (bei Zweifarbig also Pik in Onyx-Schwarz, Karo in Rubin-Rot), 30 pt, ohne Hintergrund.
- Basic-Sets: das flache SF-Symbol in der Setfarbe auf einem weißen Kreis (32 pt, Symbol 21 pt), wie in den ersten Entwürfen. Der weiße Kreis löst dort auch das Kontrastproblem von Kreuz auf dunklem Grund.

**Es entfallen** Klassisch, Turnierbild, Deutsches Blatt, Modern, Großdruck und Nacht.

- Das 32er-Blatt wird damit immer mit französischen Farben gezeigt, `DeckNaming.german` und `AcornShape` werden am Tisch nicht mehr gebraucht.
- Großdruck entfällt als eigenes Set. Vorschlag: Die Eckzeichen wachsen ab den Bedienungshilfen-Schriftgrößen von Dynamic Type um den Faktor 1,3.
- **Migration:** Ein gespeichertes `tournament` (Turnierbild, vierfarbig) wird zu Edelsteine Bunt, alle anderen alten Werte werden zu Edelsteine Zweifarbig. Unbekannte Werte und Neuinstallationen bekommen den Standard Edelsteine Zweifarbig.

### Tisch: nicht mehr wählbar

- Die Einstellung „Tisch“ (`TableStyle`: Schiefer, Nacht, Filzgrün) entfällt ersatzlos, ebenso `AppSettings.table` und der gespeicherte Schlüssel `table`.
- Der Tisch ist immer der Edelstein-Tisch (`GemTableBackground`).

### Einstellungsseite

- Unter „Darstellung“ steht nur noch das Kartenset. Tisch und Kartenrückseite sind nicht mehr wählbar. Das Kartenset erscheint als 2 × 2-Auswahl mit je einer kleinen Vorschaukarte (Herz-Ass und Pik-König nebeneinander), die Auswahl mit `accent`-Ring.

### Kartenrückseite: immer rot

- Die Einstellung „Kartenrückseite“ (`CardBackStyle`: Blau, Rot, Grün, Dunkel) entfällt, ebenso `AppSettings.cardBack` und der gespeicherte Schlüssel `cardBack`.
- Die Rückseite ist immer rot (bisher `CardBackStyle.red`). Das betrifft u. a. die eigene Karte in der blinden Runde (`BlindHandView`) und alle verdeckten Karten.

## 14. Noch nicht gezeichnet

Diese Ansichten folgen denselben Bausteinen und brauchen keinen eigenen Entwurf, sollten aber kurz abgestimmt werden:

1. **Stich entschieden** und **Rundenende** im neuen Look. Aufbau wie in den Screens 3 und 4 auf dem Canvas, mit Steinen statt Avataren und ohne graue Kästen.
2. **iPad:** gleicher Aufbau wie im Querformat, Tisch und Karten skaliert, Plätze mit mehr Abstand.
3. **Endstand, Punkteblock, gespielte Stiche:** Steine statt Initialen.
