# Japonské nahrávky

[vety.txt](../assets/audio/ja/vety.txt) obsahuje podklady pre 381 nahrávok, jeden záznam na riadok. Poradie zodpovedá [audio_ja.json](../data/audio_ja.json). Manifest spája zdrojový text, hlas Supertonic a ID slovníkovej vety alebo gramatického príkladu. Pri šablóne s premennou nahrávka predvedie konkrétny príklad.

Godot číta MP3 z `assets/audio/kotoba.pak`. Ide o archív ZIP, ktorý obsahuje aj dve krátke zvučky za správnu a nesprávnu odpoveď. Surové MP3 v `assets/audio/ja/` slúžia na lokálnu syntézu. Git a Android export ich vynechávajú.

Keď pribalená nahrávka chýba, na Androide sa pri japonských položkách zobrazí tlačidlo pre systémový hlas. Po ťuknutí sa použije nainštalovaný offline hlas a pri nedostupnosti aplikácia zobrazí vysvetlenie. Na PC sa tlačidlo zobrazuje pri položkách s nahrávkou. Postup overenia je v [ANDROID.md](ANDROID.md).

## Doplnenie nahrávok

Pridaj ID, japonský text, hlas a overenú hiraganu do manifestu. Vygeneruj klipy s lokálnym Supertonicom a FFmpeg a obnov archív.

```powershell
python tools/generate_audio.py ../py_AI_voice_dubbing
python tools/pack_audio.py
```

Generátor používa hlasy z manifestu a pri opakovanom spustení využíva lokálne hotové klipy. Voľba `--randomize` rozdelí záznamy medzi dva mužské a dva ženské hlasy mimo F5. Baliaci skript preberá existujúce klipy z archívu, ak ich surová kópia v pracovnom priečinku chýba.

Denné lekcie používajú rovnaký Supertonic postup. Každá dávka má vlastný `data/daily/RRRR-MM-DD.pak`, ktorý spája nové slovíčka, vety a MP3. Podrobnosti sú v [DENNY_TEST.md](DENNY_TEST.md).
