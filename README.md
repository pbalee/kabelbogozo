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
  "ropes": [
    { "color": "#D85A30", "layer": 2, "points": [[120, 180], [280, 230], [380, 420], [600, 610]] }
  ]
}
```

- A tábla 600 × 800 egység.
- `points`: az első pont a fej (ezt fogja meg a játékos), az utolsó a kivezető, ami a tábla szélén legyen.
- `layer`: nagyobb szám = feljebb van. Két egymást keresztező zsinór nem lehet azonos rétegben.

## Pályagenerátor

A 4–30. pályát a `tools/gen_levels.py` készíti (rögzített véletlenmaggal, így újrafuttatva ugyanazt adja).
Minden szál más rétegben van, ezért minden pálya megoldható. Ellenőrzi a fejek és kivezetők távolságát,
a kereszteződések szögét, a hajtűkanyarokat és a túl közel futó szálakat.

```
python3 tools/gen_levels.py --preview   # pályák + docs/levels_preview.png
```

## Export

Androidhoz az exportbeállításoknál a „Filters to export non-resource files” mezőbe írd be: `*.json`
(különben a pályák nem kerülnek a csomagba).

## Tervek

- Gyűrű: két szál egy karikán át fut, az egyik húzása mozgatja a másikat.
- Rugalmas szál: csak addig marad kint, amíg tartod.
- Lakat: csak egy másik szál kivétele után nyílik.
- Csomó: két összekötött szál, meghatározott bontási sorrenddel.
- Pályagenerátor: visszafelé építkezik, így minden pálya megoldható.
