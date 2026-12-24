# HandBrake 1.12.0 mit SVT-AV1-PSYEX für Ubuntu

**Ubuntu und Xubuntu 26.04 LTS · amd64** · [Testprotokoll und Patchanalyse](ANALYSE.md)

[**Aktuellste Ubuntu-Version herunterladen**](https://github.com/MrSepp/HandBrake-PSYEX-Ubuntu/releases/latest) · [Alle Versionen](https://github.com/MrSepp/HandBrake-PSYEX-Ubuntu/releases)

Neue Releases enthalten die beiden ausführbaren Programme als separate Downloads, zusammen mit der Datei `SHA256SUMS`. Die Versions- und Plattformangaben stehen in den Dateinamen. Ältere Releases wurden für Ubuntu 24.04 gebaut und können noch TAR.GZ-Archive enthalten. Aufgrund der unterschiedlichen Bibliotheks-ABIs bitte für Ubuntu 26.04 ausschließlich die neuen, mit `ubuntu26.04` gekennzeichneten Dateien verwenden. Für die Installation auf einem bestehenden Ubuntu-Desktop genügt der Download mit den passenden Laufzeitbibliotheken. Anmeldung bei GitHub mit Zugriff auf das private Repository ist erforderlich.

| Datei | Verwendung |
| --- | --- |
| `ghb` | GTK-Oberfläche mit eigenem Konfigurationsordner, normalerweise unter `~/.config/ghb-psyex` |
| `HandBrakeCLI` | Kommandozeile für einzelne Aufträge und Skripte |

## Herunterladen und starten

1. [Aktuellstes Release öffnen](https://github.com/MrSepp/HandBrake-PSYEX-Ubuntu/releases/latest).
2. Unter **Assets** die gewünschten Binärdateien (`ghb-…-ubuntu26.04-amd64` und/oder `HandBrakeCLI-…-ubuntu26.04-amd64`) sowie `SHA256SUMS` laden. Die automatisch von GitHub angebotenen Source-Code-Archive sind nicht die ausführbaren Programme.
3. Die Downloads in einem neuen Ordner ablegen. GitHub-Downloads müssen auf Ubuntu erst ausführbar gemacht werden.

Für beide Programme im Download-Ordner:

```bash
sha256sum -c SHA256SUMS &&
mkdir -p "$HOME/Programme/HandBrake-PSYEX" &&
install -m 755 ghb-*-ubuntu26.04-amd64 "$HOME/Programme/HandBrake-PSYEX/ghb" &&
install -m 755 HandBrakeCLI-*-ubuntu26.04-amd64 "$HOME/Programme/HandBrake-PSYEX/HandBrakeCLI" &&
cd "$HOME/Programme/HandBrake-PSYEX" &&
./HandBrakeCLI --version &&
./ghb
```

Wer nur die Oberfläche benötigt, lädt `ghb-…` und `SHA256SUMS` und kann sie direkt starten:

```bash
sha256sum --ignore-missing -c SHA256SUMS &&
chmod +x ghb-*-ubuntu26.04-amd64 &&
./ghb-*-ubuntu26.04-amd64
```

## Automatische Releases

Änderungen am Code auf `main` starten einen [GitHub-Actions-Build](https://github.com/MrSepp/HandBrake-PSYEX-Ubuntu/actions/workflows/ubuntu.yml). Ein manueller Lauf über **Run workflow** auf `main` ist ebenfalls möglich. Pull Requests werden getestet, aber nicht veröffentlicht. Bei einem Fehler in Build oder Tests bleibt das bisherige Release unverändert.

Der Tag enthält HandBrake-Version, PSYEX-Version, Buildnummer und Versuch, z. B. `v1.12.0-psyex3.0.2-B-build.2.1`. Veröffentlichte Dateien werden nicht überschrieben. Ältere Releases bleiben erhalten, und ein nachträglich wiederholter älterer Build verdrängt keinen neueren erfolgreichen Build als **Latest**. Der Actions-Zwischenspeicher bleibt 30 Tage verfügbar, soweit die Repository-Einstellungen das zulassen.

Das Zielsystem und die Versionen der gepatchten Quellen sind in `versions.env` festgelegt. Eine neue HandBrake- oder PSYEX-Version wird erst nach gezielter Prüfung der Quellstände, Patch-Anpassung und erfolgreichen Tests übernommen. Ein Build allein aktualisiert keine Upstream-Version.

## Lokal bauen

Auf Ubuntu 26.04 amd64 mit aktuellem Rust Stable samt Cargo im Suchpfad. Die GitHub-Runner stellen Rust bereit. Bei einem lokalen Build mit veraltetem Ubuntu-Rust kann der Bau von libdovi scheitern. Die folgenden Befehle im entpackten Projektordner ausführen. Die ersten beiden installieren Systempakete. Der Build selbst läuft ohne Root-Rechte.

```bash
sudo apt-get update
xargs sudo apt-get install -y --no-install-recommends < dependencies.txt
rustc --version && cargo --version
JOBS=4 bash build.sh
```

Die Ausgabe landet nach den Tests in `dist/`. Einen früheren Ausgabeordner vor einem neuen Lauf umbenennen. Das Skript arbeitet in einem neuen temporären Ordner und ändert keinen HandBrake-Checkout. Es braucht freien Platz unter `/tmp` (oder einem per `TMPDIR` gesetzten absoluten Arbeitsverzeichnis auf der SSD, falls `/tmp` ein kleiner RAM-Datenträger ist) und Internetzugang. Die Hauptquellen, cpuinfo und cargo-c sind über SHA-256 festgelegt. Ubuntu-Pakete, Rust-Umgebung und einige transitive Abhängigkeiten können sich verändern.

## Auf dem Zielrechner

Bei fehlenden Bibliotheken auf Ubuntu 26.04 können die folgenden Pakete per APT installiert werden. Die Paketnamen orientieren sich an der Systemdiagnose und den bisher benötigten Bibliotheken. Die Buildprotokolle geben die tatsächlich dynamisch verlinkten Bibliotheken aus. Andere Ubuntu-Versionen können abweichende Binärschnittstellen aufweisen.

```bash
sudo apt-get update
sudo apt-get install libgtk-4-1 libjansson4 libass9 libvpx12 liblzma5 libspeex1 libmp3lame0 libopus0 libva-drm2 zlib1g libdrm2 libstdc++6 libva2 libbz2-1.0 libturbojpeg0 libxml2-16 libtheora1 libtheoradec2 libtheoraenc2 libvorbis0a libvorbisenc2 libx264-165 libnuma1
```

Die Programme sind dynamisch gelinkt. Die bisherige Flatpak-Installation liefert ihre Bibliotheken nur innerhalb der Sandbox. Fehlende Bibliotheken für den nativen Build lassen sich im Installationsverzeichnis mit `ldd ./ghb` und `ldd ./HandBrakeCLI` prüfen. Ein separates Übersetzungspaket, Menüeinträge und Desktop-Icons werden nicht mitgeliefert. Die Oberfläche kann daher auf Englisch erscheinen. Das bestehende Flatpak kann parallel installiert bleiben. Presets zuerst exportieren und einzeln prüfen.

Intel Quick Sync ist im Build aktiviert. PSYEX kodiert auf der CPU. Die Zielhardware Intel Alder Lake-P unterstützt laut VA-API-Profilen AV1-Dekodierung, aber keine AV1-Hardwarekodierung. H.264- und HEVC-Hardwarekodierung sind verfügbar. Die tatsächliche QSV-Funktion im Fork muss noch auf dem Zielgerät geprüft werden. Der Encoder verwendet CPU-SIMD zur Laufzeit; es wird kein auf die ggf. abweichende Runner-CPU beschränktes architekturspezifisches Profil erzwungen. Der Build verzichtet auf NVENC, NVDEC und VCE. QSV und Dolby Vision müssen bei der Konfiguration erkannt werden, sonst bricht der Build ab.

## Getestete Startwerte für AV1 10 Bit

In der Oberfläche **AV1 10-bit (SVT-AV1-PSYEX)** wählen, Preset **4**, konstante Qualität **RF 30**, Tune **vq**. Als erweiterte Optionen eignet sich für einen ersten Vergleich der folgende Block.

```text
keyint=250:aq-mode=2:sharpness=1:enable-restoration=1:spy-rd=1:noise-norm-strength=1:hbd-mds=1:chroma-qm-max=14:qp-scale-compress-strength=1.5:qm-min=2
```

Die technischen Tests belegen, dass die Optionen akzeptiert werden. Für den Qualitätstest dieselbe dunkle Szene, dieselbe schnelle Bewegung und eine Szene mit Hauttönen sowohl mit dem regulären Encoder als auch mit PSYEX kodieren. Dateigröße, Laufzeit und Bildqualität bei vergleichbarer Dateigröße bewerten. Gleiche RF-Werte garantieren keine gleiche Qualität. Bei unerwünschten Konturen oder Banding zusätzlich `spy-rd=0` testen.

## Herkunft

Der Patch bezieht sich auf den [offiziellen HandBrake-Quellstand](https://github.com/HandBrake/HandBrake/releases/tag/1.12.0) und integriert [BlueSwordM/svt-av1-psyex](https://github.com/BlueSwordM/svt-av1-psyex/tree/59d1a025698f2ca7b4c4b0e833937dd15e382494). Vorarbeiten von [kentooo](https://github.com/kentooo/HandBrake-SVT-AV1-PSYEX) und [njooobe](https://github.com/njooobe/HandBrake-SVT-AV1-PSY) sind in der Analyse dokumentiert. Inoffizieller Build. Die GPLv2 liegt in COPYING. Bei Weitergabe der Programme auch die zugehörigen Quellstände, Änderungen, Buildskripte und Lizenztexte bereitstellen.
