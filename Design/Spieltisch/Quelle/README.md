# Quellskripte

Die Farbsymbole und Steine werden per Python erzeugt (Facetten, Licht von oben links wie in `Design/Herz-Zehn/Quelle/build.py`).

```sh
cd Design/Spieltisch/Quelle
mkdir -p assets
python3 farben.py            # assets/suit-*.svg (auch zweifarbig), assets/card-face.svg
python3 steine.py            # assets/stone-*.svg (Saphir, Rubin, Amethyst, Smaragd …)
python3 steine_varianten.py  # assets/alt-*.svg (Bernstein, Aquamarin-Stumpf und verworfene Varianten)
```

Zuordnung zu den fertigen Assets in `RuffUnRunner/Spieltisch.xcassets`:

| Skript-Ausgabe | Asset |
|---|---|
| `suit-herz.svg` / `suit-karo.svg` / `suit-pik.svg` / `suit-kreuz.svg` | `SuitHearts` / `SuitDiamonds` / `SuitSpades` / `SuitClubs` |
| `suit-karo-rot.svg` / `suit-pik-schwarz.svg` | `SuitDiamondsRed` / `SuitSpadesBlack` (Edelsteine Zweifarbig) |
| `card-face.svg` | `CardFaceGem` |
| `alt-bernstein.svg` | `StoneAmber` |
| `stone-saphir.svg` | `StoneSapphire` |
| `alt-aqua-stumpf.svg` | `StoneAquamarine` |
| `stone-rubin.svg` | `StoneRuby` |
| `stone-amethyst.svg` | `StoneAmethyst` |
| `stone-smaragd.svg` | `StoneEmerald` |

`stone-citrin.svg`, `stone-aquamarin.svg` und die übrigen `alt-*.svg` sind verworfene Entwürfe und werden nicht gebraucht.
