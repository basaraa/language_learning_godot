# Mapa projektu

| Cesta | Obsah |
|---|---|
| `project.godot`, `scenes/main.tscn` | Vstup do Godotu, kompatibilný renderer a hlavná scéna |
| `scripts/app.gd`, `ui.gd`, `ui_icon.gd` | Navigácia, responzívne rozloženie a motívy |
| `scripts/library.gd` | Slovník, kategórie, gramatika, kana, kanji, slovesné tvary a nahrávky |
| `scripts/practice.gd`, `quiz_choices.gd` | Kartičky, opakovanie, test, Cesta zvukom a výber porovnateľných možností |
| `scripts/sentence_train.gd` | Vlak viet, skladanie viet z vagónov s ťukaním aj potiahnutím |
| `addons/kotoba_android/` | Natívny offline hlas Androidu a jeho registrácia pri exporte |
| `scripts/content_editor.gd` | Úprava slovníka, gramatiky, príkladových viet a kanji |
| `scripts/store.gd`, `japanese.gd` | Nastavenia, dátové tabuľky, SRS, história, audio a prepis do hiragany |
| `data/catalog.json` | Obsah z Reactu s pôvodnými identifikátormi, slovenčinou a angličtinou |
| `data/catalog_fixes.json`, `extra_words.json` | Opravy pôvodných položiek podľa ID a nové výrazy vrátane častí viet pre hru |
| `data/response_questions.json` | Väzby medzi otázkou, správnou replikou a tromi vierohodnými alternatívami |
| `scripts/daily_lesson.gd`, `data/daily/` | Výber denného testu a doplnkové balíky učiva pre PC |
| `data/audio_ja.json`, `assets/audio/kotoba.pak` | Manifest japonských nahrávok a balík MP3 klipov aj zvučiek |
| `assets/art/`, `assets/fonts/` | Obálka s Fudži a písmo Noto Sans JP vrátane licencie |
| `tools/` | Import katalógu, opravy anglických prekladov a generovanie audio ukážok |

Rozhranie používa `Store.t(sk, en)`, obsah `Store.localized(row)` a japonské čítania `Store.japanese(row)`. Zdroj poskytuje najmä romaji. Hiragana sa dopĺňa prepisom. Overený zápis má prednosť, ak je uvedený v zázname alebo v audio manifeste.

Profil sa ukladá lokálne do `user://kotoba.json` a obsahuje nastavenia, vlastné záznamy aj pokrok. Port preberá štartovacie tabuľky Reactu. Prehliadačový profil a jeho história sú samostatné.

Katalóg obnovíš cez Node.js s podporou `stripTypeScriptTypes`. Importér aplikuje opravy z `catalog_fixes.json`. Godot k nemu pri štarte načíta `extra_words.json`. Pôvodné ID udržujú väzbu na nahrávky a pokrok.

```powershell
node tools/import_seed.mjs ../React-JapaneseLearningApp
godot_console --headless --editor --path . --import
godot_console --headless --path . --quit-after 3
```

Pri úprave rozloženia prejdi úzke aj široké okno. Na úzkej obrazovke sú hlavné voľby dole a ďalšie učivo pod **Viac**.

Prepínač **Pridať otázky z rozhovoru** v teste vyhradí približne 30 % otázok na výber vhodnej japonskej odpovede. Uprednostní situácie z vybranej kategórie. Zadanie aj možnosti rešpektujú globálny zápis romaji/hiragana. Pri pridávaní situácie používaj ID existujúcich záznamov, súvisiace celé odpovede a len jednu významovo správnu možnosť.

Plánovanie, príprava učiva, opakovanie chýb a história dokončených testov sú popísané v [DENNY_TEST.md](DENNY_TEST.md).

Android export je popísaný v [ANDROID.md](ANDROID.md). Preset zahŕňa `data/*.json` aj `assets/audio/*.pak`.
