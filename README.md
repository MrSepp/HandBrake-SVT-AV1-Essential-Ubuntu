# HandBrake 1.12.0 mit SVT-AV1-PSYEX für Ubuntu

**Ubuntu und Xubuntu 24.04 LTS · amd64** · [Build 1 erfolgreich](https://github.com/MrSepp/HandBrake-PSYEX-Ubuntu/actions/runs/51660245320) · [Testprotokoll und Patchanalyse](ANALYSE.md)

[Build 1 als ZIP herunterladen](https://github.com/MrSepp/HandBrake-PSYEX-Ubuntu/actions/runs/51660245320/artifacts/17799467571) · verfügbar bis 23.01.2027, solange das Artefakt erhalten bleibt. Die Anmeldung bei GitHub mit Zugriff auf das Repository ist erforderlich.

Das ZIP enthält ein TAR-Archiv mit genau zwei ausführbaren Programmen. Für die Installation auf einem bestehenden Ubuntu-Desktop genügt der Download mit den passenden Laufzeitbibliotheken.

| Datei | Verwendung |
| --- | --- |
| `ghb` | GTK-Oberfläche mit eigenem Konfigurationsordner, normalerweise unter `~/.config/ghb-psyex` |
| `HandBrakeCLI` | Kommandozeile für einzelne Aufträge und Skripte |

## Herunterladen und starten

1. [GitHub Actions öffnen](https://github.com/MrSepp/HandBrake-PSYEX-Ubuntu/actions/workflows/ubuntu.yml). Bei Änderungen am Code auf `main` startet der Build automatisch. Pull Requests werden ohne Ausgabe eines Downloadpakets geprüft.
2. Für einen manuellen Build **Run workflow** wählen und den Branch `main` bestätigen.
3. Den erfolgreichen Lauf öffnen und unter **Artifacts** das Ubuntu-Archiv laden. Das äußere ZIP entpacken. Das darin enthaltene TAR-Archiv bewahrt die Ausführungsrechte. Den SHA-256-Wert des TAR-Archivs mit der Zusammenfassung des Laufs vergleichen.

```bash
sha256sum HandBrake-PSYEX-1.12.0-ubuntu24.04-amd64.tar.gz
mkdir -p "$HOME/Programme/HandBrake-PSYEX"
tar -xzf HandBrake-PSYEX-1.12.0-ubuntu24.04-amd64.tar.gz -C "$HOME/Programme/HandBrake-PSYEX"
cd "$HOME/Programme/HandBrake-PSYEX"
./HandBrakeCLI --version
./ghb
```

Der Workflow speichert das Ergebnis 30 Tage als Actions-Artefakt, soweit die Repository-Einstellungen das zulassen. Er erstellt und löscht keine GitHub-Releases. Ein Zeitplan wäre bei unveränderten Quellständen wenig hilfreich. Aktualisierungen erfolgen gezielt nach Prüfung des neuen HandBrake- und Encoder-Stands.

## Lokal bauen

Auf Ubuntu 24.04 amd64 mit aktuellem Rust Stable samt Cargo im Suchpfad. Die GitHub-Runner stellen Rust bereit. Bei einem lokalen Build mit veraltetem Ubuntu-Rust kann der Bau von libdovi scheitern. Die folgenden Befehle im entpackten Projektordner ausführen. Die ersten beiden installieren Systempakete. Der Build selbst läuft ohne Root-Rechte.

```bash
sudo apt-get update
xargs sudo apt-get install -y --no-install-recommends < dependencies.txt
rustc --version && cargo --version
JOBS=4 bash build.sh
```

Die Ausgabe landet nach den Tests in `dist/`. Einen früheren Ausgabeordner vor einem neuen Lauf umbenennen. Das Skript arbeitet in einem neuen temporären Ordner und ändert keinen HandBrake-Checkout. Es braucht freien Platz unter `/tmp` und Internetzugang. Die Hauptquellen, cpuinfo und cargo-c sind über SHA-256 festgelegt. Ubuntu-Pakete, Rust-Umgebung und einige transitive Abhängigkeiten können sich verändern.

## Auf dem Zielrechner

Bei fehlenden Bibliotheken auf Ubuntu 24.04 können die folgenden Pakete per APT installiert werden. Die Liste orientiert sich an den direkt verlinkten Bibliotheken von Build 1. Für andere Ubuntu-Versionen können Paketnamen und Binärschnittstellen abweichen.

```bash
sudo apt-get update
sudo apt-get install libgtk-4-1 libjansson4 libass9 libvpx9 liblzma5 libspeex1 libmp3lame0 libopus0 libva-drm2 zlib1g libdrm2 libstdc++6 libva2 libbz2-1.0 libturbojpeg libxml2 libtheora0 libvorbis0a libvorbisenc2 libx264-164 libnuma1
```

Die Programme sind dynamisch gelinkt. Die bisherige Flatpak-Installation liefert ihre Bibliotheken nur innerhalb der Sandbox. Fehlende Bibliotheken für den nativen Build lassen sich im entpackten Verzeichnis mit `ldd ./ghb` und `ldd ./HandBrakeCLI` prüfen. Ein separates Übersetzungspaket, Menüeinträge und Desktop-Icons werden nicht mitgeliefert. Die Oberfläche kann daher auf Englisch erscheinen. Das bestehende Flatpak kann parallel installiert bleiben. Presets zuerst exportieren und einzeln prüfen.

Intel Quick Sync ist im Build aktiviert. PSYEX kodiert auf der CPU. Die Leistung der GPU und die Verfügbarkeit passender Gerätetreiber wurden nicht getestet. Der Build verzichtet auf NVENC, NVDEC und VCE. QSV und Dolby Vision müssen bei der Konfiguration erkannt werden, sonst bricht der Build ab.

## Getestete Startwerte für AV1 10 Bit

In der Oberfläche **AV1 10-bit (SVT-AV1-PSYEX)** wählen, Preset **4**, konstante Qualität **RF 30**, Tune **vq**. Als erweiterte Optionen eignet sich für einen ersten Vergleich der folgende Block.

```text
keyint=250:aq-mode=2:sharpness=1:enable-restoration=1:spy-rd=1:noise-norm-strength=1:hbd-mds=1:chroma-qm-max=14:qp-scale-compress-strength=1.5:qm-min=2
```

Die technischen Tests belegen, dass die Optionen akzeptiert werden. Für den Qualitätstest dieselbe dunkle Szene, dieselbe schnelle Bewegung und eine Szene mit Hauttönen sowohl mit dem regulären Encoder als auch mit PSYEX kodieren. Dateigröße, Laufzeit und Bildqualität bei vergleichbarer Dateigröße bewerten. Gleiche RF-Werte garantieren keine gleiche Qualität. Bei unerwünschten Konturen oder Banding zusätzlich `spy-rd=0` testen.

## Herkunft

Der Patch bezieht sich auf den [offiziellen HandBrake-Quellstand](https://github.com/HandBrake/HandBrake/releases/tag/1.12.0) und integriert [BlueSwordM/svt-av1-psyex](https://github.com/BlueSwordM/svt-av1-psyex/tree/59d1a025698f2ca7b4c4b0e833937dd15e382494). Vorarbeiten von [kentooo](https://github.com/kentooo/HandBrake-SVT-AV1-PSYEX) und [njooobe](https://github.com/njooobe/HandBrake-SVT-AV1-PSY) sind in der Analyse dokumentiert. Inoffizieller Build. Die GPLv2 liegt in COPYING. Bei Weitergabe der Programme auch die zugehörigen Quellstände, Änderungen, Buildskripte und Lizenztexte bereitstellen.
