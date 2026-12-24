# Build und Tests

## Quellstände

Die Versionen stehen in [`versions.env`](versions.env). [`prepare.sh`](prepare.sh) lädt die HandBrake-, SVT-AV1-Essential- und cargo-c-Archive, prüft SHA-256 und den HandBrake-Commit und wendet [`essential.patch`](essential.patch) ohne Fuzz an.

Die Integration ersetzt die reguläre SVT-AV1-Bibliothek durch Essential. Die 10-Bit-Encoder-ID bleibt erhalten; die separate 8-Bit-Ausgabe entfällt. Encodername, Versionsmeldung und GTK-Konfigurationspfad werden angepasst. Die A01-Korrektur von HandBrake bleibt erhalten; A02 für reguläres SVT-AV1 entfällt, da Essential die PD0-Neighbor-Arrays selbst bindet. Ungültige Encoderoptionen führen zum Abbruch; die numerische Parsung der Bibliothek wird nicht verändert.

## Lokaler Build

Ubuntu 26.04 LTS, amd64; aktuelles Rust Stable mit Cargo sowie Internetzugriff. Als normaler Benutzer ausführen (nur die Paketinstallation benötigt Root):

```bash
sudo apt-get update
xargs sudo apt-get install -y --no-install-recommends < dependencies.txt
sudo locale-gen de_DE.UTF-8
rustc --version && cargo --version
JOBS=4 bash build.sh
```

Der Build arbeitet in einem temporären Verzeichnis (`TMPDIR` optional). `JOBS` ist auf sechs begrenzt. Ausgabe nach bestandenen Tests: `dist/ghb`, `dist/HandBrakeCLI`. Ein bereits vorhandenes `dist/` zuerst umbenennen. Bei Bedarf können geprüfte Quellarchive über `ARCHIVES` (absoluter Verzeichnispfad) bereitgestellt werden.

GTK, Intel QSV und libdovi müssen bei der Konfiguration erkannt werden. NVENC/NVDEC werden deaktiviert. Essential wird statisch eingebunden und wählt CPU-SIMD zur Laufzeit. Die Anwendungen sind ansonsten dynamisch gelinkt. Festgelegte Hauptquellarchive gewährleisten nachvollziehbare Quellstände, nicht zwingend byteidentische Builds (Systempakete, Rust und transitive Abhängigkeiten können variieren).

## Laufzeitabhängigkeiten

Der Zielrechner benötigt passende Ubuntu-26.04-Bibliotheken. Bei fehlenden Bibliotheken zunächst im Download- bzw. Installationsordner prüfen:

```bash
ldd ./ghb
ldd ./HandBrakeCLI
```

Bei versionierten Dateien die tatsächlichen Dateinamen verwenden. Die CI gibt die vollständige dynamische Abhängigkeitsliste aus. Typische Laufzeitpakete auf Ubuntu 26.04:

```bash
sudo apt-get update
sudo apt-get install libgtk-4-1 libjansson4 libass9 libvpx12 liblzma5 libspeex1 libmp3lame0 libopus0 libva-drm2 zlib1g libdrm2 libstdc++6 libva2 libbz2-1.0 libturbojpeg0 libxml2-16 libtheora1 libtheoradec2 libtheoraenc2 libvorbis0a libvorbisenc2 libx264-165 libnuma1
```

Keine Zusage für andere Distributionen oder Ubuntu-Versionen. Flatpak-Abhängigkeiten stehen nativen Programmen nicht automatisch zur Verfügung. Desktop-Integration und separate Übersetzungsdateien sind nicht Bestandteil der Release-Assets.

## CI und Veröffentlichungen

[Ubuntu-Workflow](.github/workflows/ubuntu.yml): Pushes mit Codeänderungen auf `main`, Pull Requests und manuelle Starts. Nur erfolgreiche Builds auf `main` können veröffentlichen. Reine Markdown-Änderungen lösen keinen Push-Build aus.

[`test.sh`](test.sh) prüft:

- x86-64-ELF, ausführbare Dateien, aufgelöste dynamische Bibliotheken und statische SVT-Verlinkung;
- GTK-Hilfe unter Xvfb (C- und deutscher Locale), CLI-Version, Essential-Versions- und SIMD-Meldung;
- AV1-10-Bit-Ausgabe aus 8- und 10-Bit-Eingaben in beiden numerischen Locales mit vollständiger Dekodierung;
- gültige Dezimaloption im C-Locale und Ablehnung inkompatibler Optionen;
- MKV mit 1920 × 1022, VFR, AVX2, RF 30, Preset 4, AAC-Passthrough und vollständiger Dekodierung.

Der deutsche CLI-Test aktiviert `setlocale` in einem Testprozess analog zu GTK. Die Testbibliothek wird nicht ausgeliefert. Nicht abgedeckt: interaktive GUI-Bedienung, QSV auf realer Hardware, vollständige HDR-/Untertitel-/Audioformatmatrix und Langzeitstabilität.

Die Publish-Stufe prüft Binärdateien und SHA-256, lädt sie in einen Release-Entwurf hoch und überprüft die veröffentlichten Assets erneut. Tags enthalten beide Upstream-Versionen und die CI-Lauf-/Versuchsnummer. Veröffentlichte Assets werden nicht ersetzt; ein älterer erneut ausgeführter Lauf darf einen neueren Release nicht als „Latest“ verdrängen.
