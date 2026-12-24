# HandBrake 1.12.0 mit SVT-AV1-Essential für Ubuntu

**Ubuntu / Xubuntu 26.04 LTS · amd64 · Essential 4.3.1-fast**

[Releases](https://github.com/MrSepp/HandBrake-PSYEX-Ubuntu/releases) · [Aktuelles Release](https://github.com/MrSepp/HandBrake-PSYEX-Ubuntu/releases/latest) · [Migration und Messungen](ESSENTIAL.md) · [Historische PSYEX-Analyse](ANALYSE.md)

Der bisherige PSYEX-Fork wird im selben Repository weitergeführt. Die alten Releases und Tags bleiben unverändert. Neuere Releases mit `essential` im Namen nutzen Essential statt PSYEX; ältere Releases mit `psyex` sind keine Essential-Builds. Der URL-Name bleibt absichtlich bestehen.

## Download und Start

Die drei separaten Release-Assets sind die versionierten Ubuntu-Binärdateien `ghb-…` und `HandBrakeCLI-…` sowie `sha256.txt`. Die automatisch erzeugten GitHub-Source-Archive sind keine Programmdateien. Anmeldung mit Repository-Zugriff ist erforderlich.

Beide Ubuntu-26.04-Programme und `sha256.txt` in einen eigenen Download-Ordner legen. Dann **in diesem Ordner** ausführen:

```bash
sha256sum -c sha256.txt &&
mkdir -p "$HOME/Programme/HandBrake-Essential" &&
install -m 755 ghb-*-essential*-ubuntu26.04-amd64 "$HOME/Programme/HandBrake-Essential/ghb" &&
install -m 755 HandBrakeCLI-*-essential*-ubuntu26.04-amd64 "$HOME/Programme/HandBrake-Essential/HandBrakeCLI" &&
LC_ALL=C.UTF-8 "$HOME/Programme/HandBrake-Essential/ghb"
```

Der Befehl nutzt absichtlich eine englische numerische Locale, damit gültige Fließkommaparameter mit Punkt funktionieren. Es wird keine globale Systemeinstellung geändert. Die englische Oberflächensprache allein garantiert keine Punkt-Locale. Der SVT-Parser wird nicht modifiziert. Der alte PSYEX kann mit dem gleichen Locale-Startbefehl weiterlaufen.

Die neue GUI nutzt normalerweise `~/.config/ghb-essential`, nicht `~/.config/ghb-psyex` oder Flatpaks Konfiguration. Die alte Warteschlange bleibt dort unverändert. **Keine queue-Dateien kopieren, keine alten Aufträge mit Essential automatisch fortsetzen.** Bestehende Presets exportieren, einzelne Presets erst in Essential importieren und die erweiterten Optionen vollständig ersetzen. Die alten Programme nicht überschreiben.

## Empfohlener Ausgangspunkt für den Transcode-Bot

i5-12600H, 1080p SDR, No Grain: MKV, AV1 10-bit (SVT-AV1-Essential), Preset 4, Tune vq, RF 30, Main, Level 4.1 (oder Auto), gleiche Bildrate/VFR, Audio-Passthrough wie bisher. Die RF-/Preset-Werte sind Ausgangspunkte, kein Versprechen identischer Qualität. Für dunkle Szenen alternativ Preset 3 / RF 29,5; bei UI-Eingabe gilt die Locale der UI. Entrauschung aus, keine künstliche Filmkörnung.

**Additional Options (komplett ersetzen):**

```text
keyint=250:film-grain=0
```

Essential bietet in diesem Stand ausschließlich 10-Bit-AV1-Ausgabe (auch bei 8-Bit-Eingang). Essential VQ setzt AQ, Matrizen, Schärfe und weitere psychovisuelle Standardwerte selbst. `qp-scale-compress-strength` ist jetzt ganzzahlig (0–8, Standard 1); 1.5 ist auch mit englischer Locale ungültig. `spy-rd` und `hbd-mds` werden von der Essential-API in diesem Quellstand nicht als Encoderoption akzeptiert. Keine alten Parameter blind übernehmen. Der bisherige Fork brach unter deutscher Locale am PSYEX-Fließkommaparameter 1.5 ab.

## Automatische Releases

Ein gebündelter Commit auf `main` oder ein manueller Workflow-Start baut und testet beide Programme. Pull Requests veröffentlichen nicht. Ein fehlgeschlagener Test veröffentlicht nichts. Der separate Publish-Job prüft die Artefakte sowie Prüfsummen und erzeugt erst danach einen Release.

Tag-Format: `v1.12.0-essential4.3.1-fast-build.N.A` mit Buildnummer und Versuch; die tatsächliche Nummer wird von GitHub Actions vergeben. Der vorherige Release bleibt bei einem Fehlschlag erhalten. Ältere Published Assets werden nicht überschrieben; ein älterer erneut ausgeführter Build verdrängt keinen neueren erfolgreichen Build als Latest. Die Upstream-Versionen und Archive sind in `versions.env` und `prepare.sh` festgelegt.

## Lokal bauen

Auf Ubuntu 26.04 amd64 mit aktuellem Rust Stable samt Cargo im Suchpfad. Die GitHub-Runner stellen Rust bereit. Bei einem lokalen Build mit veraltetem Ubuntu-Rust kann der Bau von libdovi scheitern. Die folgenden Befehle im entpackten Projektordner ausführen. Die ersten beiden installieren Systempakete. Der Build selbst läuft ohne Root-Rechte.

```bash
sudo apt-get update
xargs sudo apt-get install -y --no-install-recommends < dependencies.txt
sudo locale-gen de_DE.UTF-8
rustc --version && cargo --version
JOBS=4 bash build.sh
```

Die Ausgabe landet nach den Tests in `dist/`. Einen früheren Ausgabeordner vor einem neuen Lauf umbenennen. Das Skript arbeitet in einem neuen temporären Ordner und ändert keinen HandBrake-Checkout. Es braucht freien Platz unter `/tmp` (oder einem per `TMPDIR` gesetzten absoluten Arbeitsverzeichnis auf der SSD, falls `/tmp` ein kleiner RAM-Datenträger ist) und Internetzugang. Die Hauptquellen und cargo-c sind über SHA-256 festgelegt. Ubuntu-Pakete, Rust-Umgebung und einige transitive Abhängigkeiten können sich verändern.

## Auf dem Zielrechner

Bei fehlenden Bibliotheken auf Ubuntu 26.04 können die folgenden Pakete per APT installiert werden. Die Paketnamen orientieren sich an der Systemdiagnose und den bisher benötigten Bibliotheken. Die Buildprotokolle geben die tatsächlich dynamisch verlinkten Bibliotheken aus. Andere Ubuntu-Versionen können abweichende Binärschnittstellen aufweisen.

```bash
sudo apt-get update
sudo apt-get install libgtk-4-1 libjansson4 libass9 libvpx12 liblzma5 libspeex1 libmp3lame0 libopus0 libva-drm2 zlib1g libdrm2 libstdc++6 libva2 libbz2-1.0 libturbojpeg0 libxml2-16 libtheora1 libtheoradec2 libtheoraenc2 libvorbis0a libvorbisenc2 libx264-165 libnuma1
```

Die Programme sind dynamisch gelinkt. Die bisherige Flatpak-Installation liefert ihre Bibliotheken nur innerhalb der Sandbox. Fehlende Bibliotheken für den nativen Build lassen sich im Installationsverzeichnis mit `ldd ./ghb` und `ldd ./HandBrakeCLI` prüfen. Ein separates Übersetzungspaket, Menüeinträge und Desktop-Icons werden nicht mitgeliefert. Die Oberfläche kann daher auf Englisch erscheinen. Das bestehende Flatpak kann parallel installiert bleiben. Presets zuerst exportieren und einzeln prüfen.

Intel Quick Sync ist im Build aktiviert. Essential kodiert auf der CPU. Die Zielhardware Intel Alder Lake-P unterstützt laut VA-API-Profilen AV1-Dekodierung, aber keine AV1-Hardwarekodierung. H.264- und HEVC-Hardwarekodierung sind verfügbar. Die tatsächliche QSV-Funktion im Fork muss noch auf dem Zielgerät geprüft werden. Der Encoder verwendet CPU-SIMD zur Laufzeit; es wird kein auf die ggf. abweichende Runner-CPU beschränktes architekturspezifisches Profil erzwungen. Der Build verzichtet auf NVENC, NVDEC und VCE. QSV und Dolby Vision müssen bei der Konfiguration erkannt werden, sonst bricht der Build ab.

## Herkunft

[HandBrake 1.12.0](https://github.com/HandBrake/HandBrake/releases/tag/1.12.0), [SVT-AV1-Essential 4.3.1-fast](https://github.com/nekotrix/SVT-AV1-Essential/releases/tag/v4.3.1-fgs_hotfix-Essential), [nekotrix/HandBrake-SVT-AV1-Essential](https://github.com/nekotrix/HandBrake-SVT-AV1-Essential) (Quellarchiv-/Patchauswahl). Der bisherige Fork und die Vorarbeiten von kentooo und njooobe sind in ANALYSE.md dokumentiert. Inoffizieller Build, GPLv2 (COPYING); bei Weitergabe auch Quellstände, Änderungen, Buildskripte und Lizenztexte bereitstellen.
