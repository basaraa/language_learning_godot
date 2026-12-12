# Denný test na PC

V Godote otvor **Tréning → Denný test**. Zahrnie nové položky plánovača z dneška a včerajška aj chyby z predošlých dní, ktoré ešte čakajú na správnu odpoveď. Každú položku zaradí najviac raz a možnosti pre výber berie z celého slovníka. Vynechaný deň nevyžaduje doplnenie dávky. V písomnom výbere smerujú zhruba tri otázky zo štyroch od japončiny k prekladu. Na zvyšku sa precvičuje opačný smer. Nové vety sa striedajú medzi posluchom a skladaním. Dieliky zahŕňajú aj nesprávne možnosti.

Kotoba ukladá neopravené chyby do `pending_mistakes` v profile `user://kotoba.json`. Ďalšia chyba dátum opakovania neposunie a správna odpoveď položku zo zoznamu odstráni. Pri prvom načítaní starého profilu Kotoba vyberie z pôvodného `mistakes` posledné známe chyby a zohľadní sériu správnych odpovedí. Pole `scheduled_on` pripája Godot z dátumu balíka a pri ostatnom učive ho vyhodnocuje ako prázdne. Bežné triedenie slovníka používa pole `added`.

V **Pokrok → História** sa dá otvoriť dokončený test. Detail zobrazí všetky dostupné otázky, označí výsledok každej z nich a pri nesprávnej odpovedi ukáže aj zvolenú alebo napísanú odpoveď, ak je ešte dostupná. Pri starších testoch so súhrnným záznamom je dostupné skóre.

## Príprava a spustenie dávky

Použi dnešný kalendárny dátum v časovom pásme Bratislavy. Ak už existuje `data/daily/RRRR-MM-DD.pak` pre dnešok, môžeš rovno spustiť test. Pri novej dávke spíš do `.godot/daily-draft.json` pole s aspoň tromi praktickými vetami a siedmimi slovami úrovne približne N5–N4. Porovnaj ich s `data/catalog.json`, `data/extra_words.json` a obsahom `lesson.json` vo všetkých doterajších denných balíkoch. Balíky sú archívy ZIP.

- Ako vzor používaj pôvodný používateľov slovník v `data/catalog.json`. Vyber výrazy, ktoré by človek bežne povedal doma, v rozhovore, pri vybavovaní, nakupovaní alebo cestovaní. Uprednostni bežné slovesá, prídavné mená a ustálené spojenia. Pred zaradením slova si skús predstaviť konkrétnu vetu z bežného rozhovoru. Vynechaj špecializované pomôcky, popisy predmetov, nápisy a formálne varianty, ak už existuje bežný výraz. Pri podozrivej prekladovej dvojici over použitie v dôveryhodnom jazykovom zdroji.
- Každý záznam obsahuje `type` (`noun`, `verb`, `adjective` alebo `sentence`), `romaji`, `kanji` (prirodzený japonský zápis), `hiragana`, prirodzené preklady `sk` a `en` a voliteľné `categories`.
- Veta má aj polia `tiles` a `kana_tiles` s rovnako rozdelenými dielikmi v poradí. Musia zložiť pôvodnú vetu. Bodku alebo otáznik môžeš pri dielikoch vynechať. Pridaj aspoň dva podobné nesprávne dieliky do `extra_tiles`, každý ako objekt s `romaji` a `hiragana`. Ich zámene musí odporovať preklad zadania.
- Publikačný skript skontroluje počet položiek, duplicitné zápisy aj dieliky. Identifikátory vytvorí sám a zabalí všetky vety so Supertonic MP3 do jedného dátumového `.pak`. Opakované spustenie v ten istý deň použije už publikovaný balík.

```powershell
$env:PYTHONUTF8 = '1'
python tools/daily_lesson.py .godot/daily-draft.json --validate-only
python tools/daily_lesson.py .godot/daily-draft.json
python tools/start_daily_quiz.py
```

Pri inej inštalácii Godotu odovzdaj spúšťaču cestu cez `--godot`. Spustí normálne okno s parametrom `-- --daily-test`. Ak je nezabalená Kotoba na PC už otvorená, spúšťač požiada existujúce okno o načítanie novej dávky a otvorenie testu.
