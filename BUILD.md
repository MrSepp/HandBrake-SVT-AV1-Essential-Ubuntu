# Build und Tests

## Quellstände

Die Versionen stehen in [`versions.env`](versions.env). [`prepare.sh`](prepare.sh) lädt die HandBrake-, SVT-AV1-Essential- und cargo-c-Archive, prüft SHA-256 und den HandBrake-Commit und wendet [`essential.patch`](essential.patch) ohne Fuzz an. [`svt-alignment.patch`](svt-alignment.patch) wird als A03 im regulären HandBrake-Contrib-Build auf Essential angewendet.

Die Integration ersetzt die reguläre SVT-AV1-Bibliothek durch Essential. Die 10-Bit-Encoder-ID bleibt erhalten; die separate 8-Bit-Ausgabe entfällt. Encodername, Versionsmeldung und GTK-Konfigurationspfad werden angepasst. Die A01-Korrektur von HandBrake bleibt erhalten; A02 für reguläres SVT-AV1 entfällt, da Essential die PD0-Neighbor-Arrays selbst bindet. A03 stellt die ausgerichtete Allokation und passende Freigabe von ModeDecisionContext sicher. Ungültige Encoderoptionen führen zum Abbruch. [`hdr-metadata.patch`](hdr-metadata.patch) ergänzt fehlende Container-Farbinformationen feldweise aus dem decodierten Bitstream und verwendet beim SVT-Parameterparsing eine lokale C-Zahlen-Locale im Encoder-Thread.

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

GTK, Intel QSV und libdovi müssen bei der Konfiguration erkannt werden. NVENC/NVDEC werden deaktiviert. Essential wird statisch eingebunden und wählt CPU-SIMD zur Laufzeit. Die Anwendungen sind ansonsten dynamisch gelinkt. Optionaler ccache nutzt Inhaltsprüfung des Compilers; CI-Cache-Schlüssel berücksichtigen Toolchain, Systempakete und Patchstände. Bei gleichen Build-Werkzeugen kann ccache frühere Objekte wiederverwenden, prüft aber Quellen und Flags. Rust-Crate-Archive werden ohne Zugangsdaten oder kompilierte Targets zwischengespeichert. Festgelegte Hauptquellarchive gewährleisten nachvollziehbare Quellstände, nicht zwingend byteidentische Builds (Systempakete, Rust und transitive Abhängigkeiten können variieren).

## Laufzeitabhängigkeiten

Der Zielrechner benötigt passende Ubuntu-26.04-Bibliotheken. Bei fehlenden Bibliotheken zunächst im Download- bzw. Installationsordner prüfen:

```bash
ldd ./ghb
ldd ./HandBrakeCLI
```

Bei versionierten Dateien die tatsächlichen Dateinamen verwenden. Die CI gibt die vollständige dynamische Abhängigkeitsliste aus. Die in [`runtime-dependencies.txt`](runtime-dependencies.txt) geführten Laufzeitpakete werden im Ubuntu-26.04-Testcontainer vor den Testwerkzeugen installiert:

```bash
sudo apt-get update
xargs sudo apt-get install -y --no-install-recommends < runtime-dependencies.txt
```

Keine Zusage für andere Distributionen oder Ubuntu-Versionen. Flatpak-Abhängigkeiten stehen nativen Programmen nicht automatisch zur Verfügung. Desktop-Integration und separate Übersetzungsdateien sind nicht Bestandteil der Release-Assets.

## CI und Veröffentlichungen

[Ubuntu-Workflow](.github/workflows/ubuntu.yml): Pushes mit Codeänderungen auf `main`, Pull Requests und manuelle Starts. Nur erfolgreiche Builds auf `main` können veröffentlichen. Reine Markdown-Änderungen lösen keinen Push-Build aus.

Die Kompilierung liefert einen privaten Kandidaten mit SHA-256. Der separate Validate-Job prüft die unveränderten Binärdateien im offiziellen Ubuntu-26.04-Container (verwendeter Image-Digest im CI-Log), zunächst nur mit Laufzeitpaketen und danach mit Testwerkzeugen. Fehlende Bibliotheken werden vor der Installation von Entwicklungs- oder Testpaketen erkannt. Ein Validierungsfehler erzeugt keinen Release; Kandidat und Diagnosen werden zeitlich begrenzt als private CI-Artefakte aufbewahrt.

[`test.sh`](test.sh) fordert:

- x86-64-ELF, ausführbare Dateien, vollständige dynamische Auflösung und statische SVT-Verlinkung; GLIBC-Anforderung höchstens 2.43, keine RPATH/RUNPATH-Einträge oder AVX-512-ISA-Mindestanforderung;
- GTK-Hilfe und sichtbares Fenster unter Xvfb, CLI-Version, Essential-Versions- und SIMD-Meldung;
- vollständige 10-Bit-AV1-Encodes/Decodes aus 8- und 10-Bit-Eingaben unter C- und deutscher Locale, jeweils automatische SIMD-Erkennung und AVX2;
- gültige Dezimaloption unter C- und deutscher Locale sowie Ablehnung inkompatibler Optionen;
- Film-Grain-Signalisierung, HDR10-Farbraum, Transferfunktion, Primärfarben und numerische statische HDR-Metadaten unter beiden Locales;
- MKV mit 1920 × 1022, VFR-Zeitstempeln, RF 30, Preset 4, AAC-Passthrough (Paketinhalt) und vollständiger Dekodierung.

Der numerische SVT-Parser selbst bleibt unverändert. HandBrake begrenzt die C-Zahlen-Locale auf die SVT-Parameterverarbeitung. Der deutsche CLI-Test aktiviert `setlocale` nur im Testprozess. Bei einem Signalabsturz wird der betroffene Test unter GDB zu Diagnosezwecken wiederholt; optimierte SVT-Symbole bleiben erhalten. Nicht abgedeckt: interaktive Bedienung, QSV auf realer Hardware, vollständige Dolby-Vision-/Untertitel-/Audioformatmatrix und Langzeitstabilität.

Der Publish-Job prüft die getesteten Dateien, lädt sie in einen Release-Entwurf hoch, verifiziert dessen exakte Assets und Bytes und veröffentlicht ihn erst dann. Danach werden Tag und Assets nochmals geprüft. Veröffentlichte Assets werden nicht ersetzt; ein älterer erneut ausgeführter Lauf darf einen neueren Release nicht als „Latest“ verdrängen.
