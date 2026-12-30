# Escape from Arbes

Krátká first-person hororová únikovka z jednoho činžáku na Arbesově náměstí na Smíchově.

Je 24. prosince, kolem čtvrté ráno. Ve sněhu vystoupíš z autobusu, dojdeš ke dveřím a jdeš nahoru do kanclu ve třetím patře, kde svítí vánoční řetěz. Je potřeba dodělat jeden ticket. Dům je skoro prázdný, jen ve druhém patře sedí Petr s Patrikem. Dvůr vede do vnitrobloku a na druhé straně stojí SSPŠ. Pak se ozve něco, co se ozvat nemělo, a z obyčejné noční směny je útěk z baráku, ve kterém se pohybuje někdo další.

Vizuálně to míří na PS1 / Silent Hill, s low-poly světem, baterkou jako hlavním světlem a pixel-art UI.

## Co v tom je

- **Celý dům:** pět pater s kancly, chodbami, schodištěm a dvorem, postavený z JSON půdorysů v `data/`.
- **Skutečné okolí:** Arbesovo náměstí, ulice kolem, vnitroblok a SSPŠ jsou postavené z dat OpenStreetMap jako lehký low-poly backdrop.
- **Ven z domu:** dá se projít náměstí, park a Preslova až ke škole a do jejího dvora.
- **Intro** nové hry začíná autobusem na Smíchovském nádraží; při načtení uložené hry je to krátká procházka od tramvaje ke dveřím.
- **Postavy** se dají oslovit, reagují na tebe a chodí po domě.
- **Zvuk:** procedurální audio a kroky podle povrchu.
- **Dva režimy:** příběh a **free roam** na volné procházení.
- **Nastavení grafiky** od Low (výchozí, běží i na slabším stroji) výš.

Co přibylo naposledy, je v [CHANGELOG.md](CHANGELOG.md).

## Jak to rozběhnout

1. Nainstaluj **[Godot 4.7](https://godotengine.org/download)** (standardní verze, ne .NET).
2. Naklonuj repo:
   ```sh
   git clone https://github.com/yan5q/escapefromarbes.git
   ```
3. V Godotu dej **Import** a vyber `project.godot`. Při prvním otevření se chvíli importují assety.
4. Spusť hru přes **F5** nebo ▶ vpravo nahoře. Startuje hlavní menu.

Z příkazové řádky:

```sh
godot --path . # spustí hru
godot --path . --editor # otevře editor
```

> Textury hlav dvou postav vznikly z fotek skutečných lidí, a proto nejsou v repu. V klonu budou mít tyhle dvě postavy hlavu bez textury. Hra jinak běží normálně.

## Ovládání

| Klávesa | Akce |
|---|---|
| WASD | chůze |
| myš | rozhlížení |
| Shift | běh (je slyšet) |
| Ctrl | přikrčení |
| E | interakce / použít předmět |
| T | baterka |
| 1–4 / kolečko | výběr předmětu |
| P | mobil |
| M | mapa |
| J | notebook s úkoly |
| Esc | pauza |

## Struktura

```
scenes/   hlavní scény (MainMenu, Main)
scripts/  GDScript: stavba levelu, hráč, NPC, HUD, příběh, loading
data/     půdorysy pater (JSON) a vygenerované okolí z OSM
shaders/  PS1 materiály, fasády města, UI efekty
assets/   textury, modely, zvuky, pixel UI
tools/    generátory (OSM město, pixel UI, textury) a screenshotovací skripty
```

Okolí se generuje skriptem `tools/gen_osm_city.py`, který bere data z `tools/osm/`. Potřebuje Python se `shapely` a výsledek zapíše do `data/osm_city.json`.

## Zdroje a licence

- Mapová data **© OpenStreetMap contributors**, [ODbL 1.0](https://www.openstreetmap.org/copyright), viz `data/OSM_ATTRIBUTION.md`.
- Modely postav: Quaternius (CC0).
- Nábytek a zvuky: Kenney (CC0), viz `ATTRIBUTION.md` v příslušných složkách.

Hra je fikce. Místo je skutečné, příběh ne.
