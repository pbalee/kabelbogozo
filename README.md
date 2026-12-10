# Kábelbogozó

Letisztult logikai játék Androidra és PC-re (Linux, Windows), Godot 4-ben.
A pályán színes zsinórok keresztezik egymást; egy zsinórt csak akkor lehet
kihúzni, ha egyetlen másik sem fekszik rajta.

## Vezérlés

- Telefonon: fogd meg a zsinór fejét (a kis dugót), és húzd végig a zsinór útján a kivezető felé.
- PC-n: ugyanez egérrel (bal gomb).
- Ha a zsinór le van fogva, csak egy kicsit enged, visszaugrik, és felvillannak a rajta fekvő szálak.

## Felépítés

- `scripts/rope.gd`: egy zsinór. A logikai alakja egy Curve2D, a látványa Verlet-lánc rugós követéssel.
- `scripts/main.gd`: pályabetöltés, felül/alul szabály, bemenet, győzelem.
- `levels/*.json`: pályák, név szerinti sorrendben.

## Pályaformátum

```json
{
  "name": "Hárman",
  "hint": "Rövid tipp a pálya alján (nem kötelező)",
  "rings": [[0, 2]],
  "ropes": [
    { "skin": 3, "layer": 2, "points": [[120, 180], [280, 230], [380, 420], [600, 610]] }
  ]
}
```

- A tábla 600 × 800 egység.
- `points`: az első pont a fej (ezt fogja meg a játékos), az utolsó a kivezető, ami a tábla szélén legyen.
- `layer`: nagyobb szám = feljebb van. Két egymást keresztező kábel nem lehet azonos rétegben.
- `skin`: a kábel kinézete, 1–15 (`textures/cable_XX.png`). Helyette `color` is megadható, akkor a legközelebbi színű kinézetet kapja.
- `rings`: gyűrűk, a `ropes` listabeli sorszámokkal (0-tól). A gyűrű a két kábel első kereszteződésénél ül; az összefogott kábelek csak együtt mozognak, és csak akkor jönnek ki, ha a csoporton kívül semmi sincs rajtuk.

## Textúrák

A `textures/cable_XX.png` csíkok a kábel-textúralapból készültek a `tools/cut_cables.py`-vel
(a script megkeresi az ismétlődést, és csempézhetővé vágja őket):

```
python3 tools/cut_cables.py textura.jpg textures/
```

## Pályagenerátor

A 4–30. pályát a `tools/gen_levels.py` készíti (rögzített véletlenmaggal, így újrafuttatva ugyanazt adja).
Minden szál más rétegben van, ezért minden pálya megoldható. Ellenőrzi a fejek és kivezetők távolságát,
a kereszteződések szögét, a hajtűkanyarokat és a túl közel futó szálakat.

```
python3 tools/gen_levels.py --preview   # pályák + docs/levels_preview.png
```

## Ikon és indítókép

Az `icon.png`, `icon.ico`, `assets/splash.png` és az Android ikonok (`assets/android/`) a kábel-textúrákból készülnek:

```
python3 tools/make_icons.py
```

## Export

Androidhoz az exportbeállításoknál a „Filters to export non-resource files” mezőbe írd be: `*.json`
(különben a pályák nem kerülnek a csomagba).

Android ikonok (Opciók → Launcher Icons):
- Main 192×192: `res://assets/android/icon_192.png`
- Adaptive Foreground 432×432: `res://assets/android/icon_fg_432.png`
- Adaptive Background 432×432: `res://assets/android/icon_bg_432.png`

## Tervek

- Rugalmas szál: csak addig marad kint, amíg tartod.
- Lakat: csak egy másik szál kivétele után nyílik.
- Csomó: két összekötött szál, meghatározott bontási sorrenddel.
- Pályagenerátor: visszafelé építkezik, így minden pálya megoldható.
