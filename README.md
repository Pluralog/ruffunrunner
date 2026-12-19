# Ruff un Runner

Universelle App (iPhone und iPad) für das Kartenspiel Rauf und Runter (Sticheraten). 3–6 Personen, 32er- oder 52er-Blatt,
solo gegen Bots, online über Game Center oder als Spielblock am echten Tisch.

## Technik

- Swift 6 (strikte Concurrency), SwiftUI, iOS 17+
- `@Observable` (Observation), SwiftData (mit CloudKit-Sync, sobald das iCloud-Entitlement aktiv ist)
- Swift Charts (Punkteverlauf, Statistik), `sensoryFeedback` (Haptik), `matchedGeometryEffect` (Kartenanimation)
- GameKit (Echtzeit-Partien, Einladungen)
- Swift Testing für die Regel-Engine, typed throws (`throws(RuleViolation)`)

## Aufbau

```
Packages/RuffEngine/          Regel-Engine als Swift-Package, rein und deterministisch
  Cards.swift                 Karten, Blätter, SplitMix64-Zufall (reproduzierbar)
  RuleSet.swift               Standard- und Hausregeln als Konfiguration
  GameState.swift             Zustand + Zug → neuer Zustand
  PlayerView.swift            Was eine Person sehen darf (Blinde Runde: alles außer der eigenen Karte)
  Bot.swift / MonteCarlo.swift  Locker (Faustregeln), Normal und Profi (Monte-Carlo)
  ScoreSheet.swift            Spielblock-Logik für den Block-Modus
RuffUnRunner/                App (synchronisierter Ordner, neue Dateien werden automatisch aufgenommen)
  Game/                       GameSession (Bots, Ablauf), Solo-Controller, Block-Modus
  Online/                     Game Center: Anmeldung, Matchmaking, Gastgeber/Gast-Protokoll
  Model/                      SwiftData-Modelle, Einstellungen, Statistik & Erfolge
  Views/                      Start, Neues Spiel, Regel-Sheet, Spieltisch, Punkteblock, Endstand, Statistik, Einstellungen
```

### Design „Edelstein“

Vorlage: `Design/Spieltisch/README.md` (Spieltisch) und `Design/Herz-Ass/` (App-Icon). Umsetzung:

- `Views/Theme/Theme.swift` – Farben (`GemTable`), Hintergrund, Steine (`Gem`, `StoneView`), Stich-Punkte (`GemPip`), Knöpfe
- `Views/Table/TableLayout.swift` – Plätze auf dem Bogen und Kartenplätze für 3–6 Personen, Hoch- und Querformat
- `Views/Cards/` – vier Kartensets (Edelsteine/Basic, zweifarbig/bunt), Rückseite immer rot
- `Spieltisch.xcassets` – Steine, facettierte Farbsymbole, Kartenfläche (SVG)

Debug-Build, für Screenshots im Simulator (Startargumente): `-demoTable 4` startet eine Solo-Partie,
`-demoAutoplay YES` lässt einen Bot deinen Platz spielen, `-demoNoBlind YES` ohne Blinde Runde,
`-demoLandscape YES` erzwingt Querformat (nur iPhone), `-demoScreen settings|stats|block|rules` öffnet einen Bereich,
`-demoRound N` lässt Bots bis Runde N vorspielen, `-demoHold YES` hält Autoplay am Rundenende an (Rundenübersicht).
Fürs iPad: `-demoCanvas 1376x1032` zeigt die App in genau dieser logischen Größe (verkleinert ins Fenster) –
so lassen sich Querformat und Split-View-Breiten wie `375x1032` prüfen, ohne zu drehen. `-demoWindow 1032x1376`
vergrößert das Fenster (iPadOS-Fenstermodus, nur vergrößern möglich). `-demoRotate YES` zeigt die Canvas um 90° gedreht:
so entstehen auf einem iPad im Hochformat echte Querformat-Screenshots (danach `sips -r 90`), ohne den Simulator zu drehen.

### App-Store-Screenshots

`Design/Screenshots/iPhone-6.9` (2868 × 1320, iPhone 18 Pro Max) und `Design/Screenshots/iPad-13` (2752 × 2064,
iPad Pro 13″), jeweils Querformat: Ansage, Stich, Rundenende, Endstand. Beispiel iPad:

```sh
xcrun simctl launch <iPad> de.pluralog.RuffUnRunner -demoTable 6 -demoRound 9 -demoNoBlind YES \
  -demoCanvas 1376x1032 -demoRotate YES
xcrun simctl io <iPad> screenshot ipad.png && sips -r 90 ipad.png
```

Auf dem iPhone statt Canvas/Rotate `-demoLandscape YES`. Für Spielszenen `-demoAutoplay YES` dazunehmen.

### iPad

- Alle vier Ausrichtungen, Split View, Slide Over und frei skalierbare Fenster. Die Hochformat-Sperre der Menüs
  gilt nur auf dem iPhone (`Orientation` in `RuffUnRunnerApp.swift`).
- Spieltisch: Ab 700 pt an der kurzen Seite wird der Tisch für 700 pt angeordnet und gleichmäßig vergrößert
  (`GameTableView.uiScale`, höchstens 1,45). Hoch-/Querformat richtet sich nach dem Seitenverhältnis, nicht nach dem Gerät.
- Menüs und Formulare: `readableWidth(_:)` begrenzt die Inhaltsbreite; der Start wird ab 860 pt zweispaltig.
- Tastatur: Ziffern 0–9 wählen die Ansage, Return bestätigt bzw. startet die nächste Runde, Esc fragt nach dem Verlassen.
  Mit Trackpad heben sich spielbare Karten unter dem Zeiger.

UI, Bots und Online-Gäste bekommen immer nur eine `PlayerView`, nie den vollen Zustand. Deshalb sieht
online niemand fremde Karten, und Bots spielen ehrlich.

## Bauen & Testen

```sh
open RuffUnRunner.xcodeproj         # Xcode 16 oder neuer

# Engine-Tests ohne Simulator:
cd Packages/RuffEngine && swift test
```

Bundle-ID `de.pluralog.RuffUnRunner`, Team `84CZYQ5UZ6`, Signierung automatisch.
`RuffUnRunner.entitlements` enthält Game Center (iCloud ist noch nicht aktiv).

## TestFlight

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
# Build-Nummer (CURRENT_PROJECT_VERSION) vorher erhöhen – jeder Upload braucht eine neue
xcodebuild -project RuffUnRunner.xcodeproj -scheme RuffUnRunner -destination 'generic/platform=iOS' \
  -configuration Release -archivePath build/RuffUnRunner.xcarchive -allowProvisioningUpdates archive
xcodebuild -exportArchive -archivePath build/RuffUnRunner.xcarchive \
  -exportOptionsPlist ExportOptions.plist -exportPath build/export -allowProvisioningUpdates \
  -authenticationKeyPath ~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8 \
  -authenticationKeyID <KEY_ID> -authenticationKeyIssuerID <ISSUER_ID>
```

Die `-authentication…`-Angaben (Teamschlüssel, siehe unten) braucht es, wenn Xcode „Failed to Use Accounts“ meldet.

Der zweite Befehl lädt direkt zu App Store Connect hoch (`destination = upload` in `ExportOptions.plist`).

## App Store Connect API (`scripts/asc.py`)

Texte aus `Design/AppStore-Texte.md` ohne Web-Oberfläche eintragen:

```sh
python3 scripts/asc.py check      # Version, Builds, vorhandene Texte
python3 scripts/asc.py metadata   # Untertitel, Werbetext, Beschreibung, Schlüsselwörter
python3 scripts/asc.py testinfo   # „Was soll getestet werden?“ für den neuesten Build
python3 scripts/asc.py appinfo    # Kategorie, Altersfreigabe 4+, Rechte, URLs, Prüfkontakt/-hinweise, neuester Build, Game Center
python3 scripts/asc.py pricing    # kostenlos, alle Länder (nur einmal nötig)
python3 scripts/asc.py screenshots  # Design/Screenshots hochladen, ersetzt die vorhandenen
```

Nicht per API möglich, nur im Browser: die Datenschutzangaben („App-Datenschutz“: keine Daten erfasst) und das
Einreichen selbst. Support- und Datenschutz-URL zeigen auf dieses Repository (`docs/PRIVACY.md`, Issues).

Der API-Schlüssel ist ein Teamschlüssel für alle Apps und liegt außerhalb der Projekte:
`~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8` und `~/.appstoreconnect/asc.json`
(`{"key_id": …, "issuer_id": …, "review_contact": {…}}`, der Prüfkontakt steht nur dort). Zur Prüfung eingereicht wird nichts.

Mit einem kostenlosen (persönlichen) Team gibt es weder Game Center noch iCloud. Dann `CODE_SIGN_ENTITLEMENTS`
leeren: Solo- und Block-Modus laufen trotzdem, gespeichert wird lokal.

## Eigene Kartensets

Ein Set ist ein Asset-Paket: Bilder mit den Namen `<prefix>_<suit>_<rank>` (z. B. `meinset_hearts_queen`)
in `Assets.xcassets`, dazu ein Eintrag in `CardSetID` und `assetPrefix` in `CardStyle`. Fehlt ein Bild,
wird die Karte gezeichnet.

## Stand gegenüber dem Konzept

Umgesetzt: alle Regeln und Hausregeln, Presets, Solo mit drei Bot-Stufen, Block-Modus, Online in Echtzeit
(Bot-Vertretung bei Verbindungsabbruch), Punkteblock, Endstand mit Teilen, Statistik, Erfolge, sechs Kartensets,
Kartenrücken, Tische, Haptik, VoiceOver-Ansagen, iCloud-Sync.

Noch offen:
- Online im Zug-um-Zug-Modus (rundenbasiertes `GKTurnBasedMatch`). Bisher gibt es nur Echtzeit.
- Widget „Letzter Spielstand“. Dafür braucht es ein Widget-Extension-Target und eine App Group.
- Wenn der Gastgeber die Partie verlässt, endet sie. Es gibt keine Host-Migration.
