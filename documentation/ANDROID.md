# Android

Preset **Android** v Godote vytvára APK pre ARM64 v `exported/Kotoba.apk`. Nainštaluj Android Gradle šablónu cez **Project → Install Android Build Template** a nastav JDK a Android SDK v editore. Ak zostavuješ aktualizáciu existujúcej aplikácie, použi rovnaký podpisový kľúč.

Zabalený doplnok `addons/kotoba_android/kotoba-speech.aar` sa exportuje spolu s APK. Po úprave jeho Java zdroja ho obnov.

```powershell
python tools/build_android_speech.py cesta/k/javac.exe cesta/k/platforms/android-36/android.jar
godot_console --headless --path . --export-debug Android exported/Kotoba.apk
```

Pri exporte s podpisom v4 vytvorí `apksigner` aj `Kotoba.apk.idsig`, ktorý patrí ku konkrétnej APK. Preset používa systémový prevod textu na reč bez povolenia na internet.

## Overenie v telefóne

1. V nastaveniach prevodu textu na reč nainštaluj japonské hlasové dáta a zapni režim lietadlo.
2. V Kotobe nájdi v slovníku **Vyvrtnutie** (anglicky **Sprain**). Po ťuknutí na reproduktor sa má ozvať systémový hlas. Kotoba skontroluje predvolenú aj ďalšie nainštalované služby a používa iba hlasy označené ako nainštalované a offline.
3. V **Nahrávkach** prehraj vetu. Odtiaľ sa prehráva pribalený Supertonic. Potiahnutím od reproduktora skontroluj posúvanie zoznamu a obyčajným ťuknutím prehrávanie.
