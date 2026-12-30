# Build, CI und Qualitätsprüfung

## Quellstände und Integration

[`versions.env`](versions.env) legt HandBrake, Essential und Ubuntu fest. [`prepare.sh`](prepare.sh) lädt die gepinnten HandBrake-, Essential- und cargo-c-Archive, prüft SHA-256 sowie den HandBrake-Commit und wendet die Patches ohne Fuzz an. Essential ersetzt reguläres SVT-AV1; die Bibliothek wird statisch eingebunden, CPU-SIMD wird zur Laufzeit gewählt.

| Patch | Zweck |
| --- | --- |
| [`upstream-fixes.patch`](upstream-fixes.patch) | Fünf HandBrake-Korrekturen: Batch-Überlauf, Kapitelnummern, Sprachcodes, Subtitle-EOF-Synchronisierung und MP4/MOV-Movie-Timescale (1000). |
| [`contrib-updates.patch`](contrib-updates.patch) | dav1d 1.6.0, libdovi 3.5.0 (Cargo-Lockfile unverändert, Fetch mit `--locked`), libvpl 2.18.0; gepinnte Archive und Upstream-Patches. |
| [`hdr-luminance.patch`](hdr-luminance.patch) | Essential-Frontend-Default für PQ/HLG auch bei HandBrakes direkter Encoder-API: Luminanz-QP-Bias 0 statt 10; explizite Optionen und SDR bleiben unverändert. |
| [`essential.patch`](essential.patch) | Essential-Integration, Encoder-ID `svt_av1_10bit`, 10-Bit-Ausgabe, Versionsmeldung und eigener GTK-Konfigurationspfad; inkompatible Encoderoptionen werden abgelehnt. HandBrakes A01 bleibt, A02 entfällt, da Essential die PD0-Neighbor-Arrays selbst bindet. |
| [`fork-about.patch`](fork-about.patch) | GTK-About: eindeutige Fork-Kennung, Essential-Version, Zielplattform und Build-Nummer. Upstream-Version, Credits, Website und Lizenz bleiben erhalten. |
| [`svt-alignment.patch`](svt-alignment.patch) | A03: ausgerichtete Allokation und passende Freigabe des ModeDecisionContext. |
| [`hdr-metadata.patch`](hdr-metadata.patch) | Fehlende Container-CICP-Werte feldweise aus dem decodierten Bitstream übernehmen; C-Zahlen-Locale auf die SVT-Parameterverarbeitung im Encoder-Thread begrenzen. |

Die SVT-Parserlogik selbst bleibt unverändert. GTK, QSV und libdovi müssen bei der Konfiguration erkannt werden; NVENC/NVDEC und LTO sind deaktiviert. Optimierte SVT-Symbole bleiben für Absturzdiagnosen erhalten. Es gibt keine CPU-spezifische Mindestanforderung an AVX-512.

## Lokaler Build

Voraussetzungen: Ubuntu 26.04 LTS (amd64), Internetzugriff, Rust Stable mit Cargo. Im Repository-Stammverzeichnis als normaler Benutzer ausführen (nur Paketinstallation und Locale-Erzeugung benötigen Root):

```bash
sudo apt-get update
xargs sudo apt-get install -y --no-install-recommends < dependencies.txt
sudo locale-gen de_DE.UTF-8
rustc --version && cargo --version
JOBS=4 bash build.sh
```

Nach den lokalen Tests liegen `dist/ghb` und `dist/HandBrakeCLI` vor. Vorhandenes `dist/` zuerst umbenennen. `JOBS` begrenzt die Build-Parallelität (maximal sechs), nicht die Encoding-Threads. Der Build erfolgt in einem temporären Verzeichnis (`TMPDIR` optional). `ARCHIVES` kann auf ein absolutes Verzeichnis mit geprüften Quellarchiven zeigen.

Die About-Kennung wird beim Kompilieren aus `versions.env` und `RELEASE_BUILD` erzeugt; CI übernimmt dieselbe aufgelöste Build-Nummer wie beim Release. Ohne Angabe steht bei lokalen Builds `Build local`. Für einen lokalen Kandidaten mit expliziter Nummer müssen Kompilierung und Vorprüfung dieselbe `RELEASE_BUILD`-Umgebungsvariable verwenden. Das generierte Headerfile wird im zugehörigen Quellpaket mitgeprüft.

ccache ist optional. Der CI-Cache berücksichtigt Toolchain, Systempakete und Patchstände; Compilerinhalte, Quellen und Flags werden berücksichtigt. Rust-Crate-Archive werden ohne Zugangsdaten oder kompilierte Targets gecacht. Gepinnte Hauptquellen gewährleisten nachvollziehbare Quellstände, aber nicht zwingend byteidentische Builds mit anderen Toolchains, Systempaketen oder transitiven Abhängigkeiten.

## Laufzeitabhängigkeiten

Native Ubuntu-26.04-Bibliotheken sind Voraussetzung. Im Download-Ordner fehlende Bibliotheken prüfen, jeweils mit dem tatsächlichen Dateinamen:

```bash
ldd ./ghb
ldd ./HandBrakeCLI
```

Die Liste [`runtime-dependencies.txt`](runtime-dependencies.txt) enthält die im sauberen Ubuntu-Testcontainer installierten Laufzeitpakete. Aus dem Repository-Stamm installierbar:

```bash
sudo apt-get update
xargs sudo apt-get install -y --no-install-recommends < runtime-dependencies.txt
```

Andere Distributionen oder Ubuntu-Versionen sind nicht validiert. Flatpak-Abhängigkeiten stehen nativen Programmen nicht automatisch zur Verfügung. Desktop-Integration und separate Übersetzungsdateien sind nicht Bestandteil der Release-Assets.

## CI und Veröffentlichungen

Der [Ubuntu-Workflow](.github/workflows/ubuntu.yml) startet ausschließlich manuell über *Actions → HandBrake Essential Ubuntu → Run workflow*. Kein binärer Build bei Push, Pull Request oder Dokumentationsänderungen.

| Eingabe | Stabiler Release | Beta-Kandidat |
| --- | --- | --- |
| Branch | `main` | `candidate/<Version>` |
| `release_build` | z. B. `8.1` | z. B. `8.1-beta.1`, danach `8.1-beta.2` |
| `publish` | `true` | `false` |

Stabile Tags: `v<HandBrake>-essential<Encoder>-build.<Build>.<Revision>`. Eine leere `release_build`-Eingabe entspricht auf `main` dem GitHub-Lauf und -Versuch. Die CI-Laufnummer ist unabhängig von der expliziten Build-Version. Beta-Läufe erzeugen nur private CI-Artefakte, keine Release-Tags. Erst nach vollständiger Validierung den exakt geprüften Kandidatencommit auf `main` übernehmen und den stabilen Workflow manuell starten. `publish=false` auf `main` führt alle Prüfungen ohne Veröffentlichung aus.

### Ablauf und Freigabe

| Phase | Prüfung / Ergebnis |
| --- | --- |
| Build | Gepinnte Quellen, Offline-Regressionstests, Kompilierung beider Programme, Contrib-Versions- und libdovi-C-API-Smoke-Test, unmittelbare ELF-/ABI- und About-Kennungsprüfung, Erstellung und Prüfung des zugehörigen Quellpakets. |
| Validate | Exakter Kandidat und Prüfsummen; unabhängiger Ubuntu-26.04-Container. Zunächst Laufzeitpakete, anschließend Testwerkzeuge, feste Qualitätsreferenzen und komplette Runtime-/Encoder-Prüfung. |
| Publish | Nur auf `main` mit `publish=true` nach erfolgreichem Validate. Exakten Quelltag anlegen/prüfen, Release-Entwurf erstellen, drei Programm-Assets und Quellarchiv hochladen, Namen und Bytes prüfen und erst dann veröffentlichen. Anschließend erneute Tag-/Asset-Prüfung. |
| Dokumentation | Separater Workflow erfasst den tatsächlichen abgeschlossenen Main-Lauf, einschließlich Fehlschlägen; kein Rebuild. |

Der Validate-Job verwendet einen eigenen Runner und den offiziellen Ubuntu-26.04-Container; der konkrete Image-Digest steht im Log. Ein fehlgeschlagenes Gate erzeugt keinen Release. Kandidaten werden 7, Diagnosen 14 Tage als private Actions-Artefakte aufbewahrt. Bestehende veröffentlichte Assets und Tags werden nicht überschrieben; ein älterer erneut ausgeführter Lauf darf keinen neueren Release als Latest verdrängen.

### Release-Berechtigungen und Wiederherstellung

Vor dem Kompilieren bei `publish=true` und erneut vor dem Publish wird der Zieltag bzw. der Workflow-Baum mit `main` verglichen. Abweichende Workflow-Dateien können die Tag-Erstellung durch den regulären Actions-Token mit HTTP 403 blockieren. Laufende Workflow-Dateien deshalb nicht verändern. Tags werden erst nach erfolgreicher Validierung exakt auf den geprüften Commit gesetzt; bestehende abweichende Tags blockieren die Freigabe. Der Entwurf nutzt `gh release create --verify-tag`, ohne implizites `target_commitish`.

[Release permission preflight](.github/workflows/release-preflight.yml) prüft manuell die Tag-/Entwurfsberechtigung des echten Actions-Tokens, Upload und bytegenauen Rückdownload. Er entfernt die eindeutig benannten eigenen Testobjekte und kontrolliert, dass Latest unverändert ist. Er kompiliert und publiziert nichts.

Bei einem Berechtigungsfehler mit bereits verifizierten Artefakten darf ein Repository-Berechtigter den Tag exakt auf den geprüften Commit setzen und ausschließlich den fehlgeschlagenen Publish-Job erneut ausführen. Niemals auf einen neueren Commit umtaggen oder Prüfungen umgehen. Details früherer Vorfälle: [CHANGELOG.md](CHANGELOG.md).

## Lokale Vorprüfung

Für Änderungen an Encoder/Build-Logik zuerst einen frischen Kandidaten aus dem aktuellen Quellstand kompilieren und denselben unabhängigen Runtime-Gate wie CI ausführen. Voraussetzungen: Ubuntu 26.04 amd64, Build-Abhängigkeiten, Docker und authentifiziertes GitHub CLI mit Leserecht für das Repository.

```bash
# Vorhandene candidate/ und diagnostics/ zuerst archivieren.
bash build.sh --compile-only
bash .github/scripts/preflight.sh
```

Der Preflight pusht nichts, startet keinen GitHub-Workflow und veröffentlicht nichts. Er prüft die Binärdateien, SHA-256, das Quellarchiv und den sauberen Runtime-Container. Vor einem Main-Push müssen diese Prüfungen erfolgreich sein; CI prüft die im jeweiligen Lauf kompilierten Dateien erneut. Wenn eine isolierte lokale Kompilierung nicht möglich ist, einen separaten Beta-Branch mit `publish=false` verwenden. Offline-Tests ohne Kompilierung stehen in [CONTRIBUTING.md](CONTRIBUTING.md#vorprüfung).

## Qualitäts-Gate und lokale Freigabe vor einem künftigen Push

### Funktions- und Laufzeitprüfung

[`test.sh`](test.sh), [`post-compile.sh`](.github/scripts/post-compile.sh) und [`runtime.sh`](.github/scripts/runtime.sh) prüfen:

| Bereich | Umfang |
| --- | --- |
| Binärdateien | x86-64 ELF, ausführbarer Dateimodus, vollständige dynamische Auflösung, statische SVT-Verlinkung, GLIBC-Anforderung höchstens 2.43, kein RPATH/RUNPATH, kein ausführbarer Stack oder AVX-512-ISA-Minimum. |
| Start | GTK-Hilfe und sichtbares Fenster unter Xvfb, CLI-Version, Encoder-Version und SIMD-Meldung. |
| AV1 | 10-Bit-Encodes/Decodes aus 8-, 10-Bit- und AV1-Quellen; automatische SIMD-Erkennung sowie AVX2, C- und deutsche Locale, gültige Dezimaloption und inkompatible Optionen als Negativtests. |
| Farbe | Film-Grain-Signalisierung, HDR10-Farbraum, Transferfunktion, Primärfarben und numerische statische HDR-Metadaten unter beiden Locales; HLG in Container und decodierten Frames; effektiver SDR-/PQ-/HLG-Luminanz-QP-Bias und expliziter HDR-Override. |
| Container, Audio, Untertitel | MKV 1920 × 1022, VFR-Zeitstempel, RF 30, Preset 4, AAC-Passthrough samt Paketinhalt; MP4-Movie-Timescale 1000, zwei AAC-Spuren, SRT-Untertitel, vollständige Dekodierung. |
| Contrib | Installierte dav1d- und libdovi-Versionen prüfen; libvpl-API-Version protokollieren; libdovi-C-API mit Upstream-Metadatenfixture (Profil 7 → 8.1, AV1-T.35-Roundtrip, ungültige Daten). |
| Stabilität | 20 Sekunden 720p (480 Frames), ungültige Mediendatei als Negativtest; GDB-Diagnose bei Signalabsturz. |

Grenzen: kein interaktiver GUI- oder realer QSV-Hardwaretest, keine vollständige HDR10+/Dolby-Vision-Dynamikmetadaten- oder Audio-/Untertitelmatrix, kein stundenlanger Stabilitäts- oder Energietest.

### Vergleichbare Qualitätsmessung

[`tests/quality.py`](tests/quality.py) vergleicht Kandidaten mit zwei fest gepinnten, per SHA-256 geprüften CLI-Referenzen ([`reference.sh`](.github/scripts/reference.sh)). Der zuletzt veröffentlichte Release ist der praktische Ausgangsstand; er ersetzt die Testreferenzen nicht automatisch.

| Test | Referenz | Parameter |
| --- | --- | --- |
| Regressionsmatrix | [Build 7.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.7.1) | Drei verlustfreie synthetische Clips (Bewegung, Textur/Rauschen, dunkler 10-Bit-Verlauf), jeweils 120 Frames, 640 × 360, 24 fps; RF 26/30/34, Preset 4, VQ, LP automatisch, Film Grain aus. |
| 1080p-SDR (ab 8.1) | [Build 8.0](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.8.0) | Synthetischer 1080p-Clip, RF 30/32/33/34, Preset 4, VQ, LP 6; XPSNR-Luma-Mittel und unteres 5%-Quantil zusätzlich diagnostisch. |
| HDR-PQ (8.1) | Build 8.0 | Synthetischer PQ-10-Bit-Verlauf mit Bewegung, RF 26/30/34, Vergleich bei gleicher Videopayload-Größe; Farbtag-Prüfung. |
| Decode und LP | Kandidat | MP4 mit LP 1 und 6, libdav1d/libaom-av1, 10-Bit-Geometrie, Framezahl und pixelidentische dekodierte Frame-Hashes bei Film Grain aus. |

Die Vergleichsgröße sind Videopaket-Bytes, nicht die Container-Gesamtgröße. Die Kandidatenqualität wird jeweils bei der Videogröße der Referenz (RF 30 bzw. RF 32) über Interpolation in logarithmischen Videopaketgrößen verglichen. Extrapolation außerhalb des Kandidatenbereichs wird abgelehnt. Fehlende Messwerte oder zu große Qualitätsverluste blockieren die Freigabe.

| Harte Regressionstoleranz | Maximaler Verlust |
| --- | ---: |
| SSIM-Mittel | 0,010 |
| SSIM, unteres 5%-Quantil | 0,025 |
| PSNR-Mittel | 1,0 dB |

Für den praktischen SDR-Test darf der Videopayload bei RF 32 zusätzlich höchstens 5 % gegenüber Build 8.0 wachsen. Das sind Alarmgrenzen, keine Garantie wahrnehmungsgleicher Qualität. XPSNR ergänzt die Diagnose, ist noch kein hartes Gate. Laufzeit, CPU-Zeit und maximaler RSS werden erfasst und bei RF 32 als Verhältnis zur Referenz ausgewiesen; gemeinsam genutzte CI-Runner sind keine belastbare Performance- oder Energiereferenz. `quality-report.json`, Einzelbildmetriken, Encoder-Logs, Toolchain- und ABI-Diagnosen liegen für 14 Tage in den Actions-Artefakten. Frameprotokolle werden in das Diagnose-Bindmount kopiert, auch über Dateisystemgrenzen hinweg; Kopierfehler blockieren den Release.

### Build 8.0: gemessene Regressionsergebnisse (damals Referenz 7.3)

Der isolierte [Beta-Lauf 8.0-beta.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51941921048) und der [stabile Lauf 8.0](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51974424219) bestanden die Prüfungen. Der stabile Lauf zeigte für die synthetische 1080p-Sequenz folgende Werte; 7.3 und 8.0 lieferten bei jedem der vier RF-Werte dieselben gemessenen Videopaketgrößen und Qualitätswerte:

| RF | Videopaket-Bytes | SSIM-Mittel | PSNR-Mittel (dB) | XPSNR-Luma (dB) |
| ---: | ---: | ---: | ---: | ---: |
| 30 | 3.951.530 | 0,960579 | 42,628 | 32,989 |
| 32 | 3.595.060 | 0,960335 | 42,346 | 32,962 |
| 33 | 3.384.951 | 0,960163 | 42,123 | 32,946 |
| 34 | 3.300.119 | 0,960124 | 42,048 | 32,942 |

Bei RF 32: Verhältnis der Videopaketgrößen 1,0; SSIM-Mittel, SSIM-p05, PSNR-Mittel und XPSNR-Mittel jeweils ohne Abweichung. Keine Encoder-, Preset- oder Compilerflag-Änderung. Aus diesem Test allein folgt kein allgemeiner Kompressions- oder Geschwindigkeitsgewinn gegenüber 7.3.

## Praxischeck: RF 32 / LP 6

Ein manueller 1080p-SDR-Vergleich (Build 7.3, Preset 4, VQ, `keyint=250:film-grain=0:lp=6`) ergab etwa 12,6 % weniger Gesamtdateigröße bei RF 32 gegenüber RF 30. Gegenüber dem früheren PSYEX-Encode lag das mittlere SSIM leicht höher und der gepoolte PSNR praktisch gleichauf, bei etwa 25 % größerer Gesamtdatei. RF 34 war kleiner, verfehlte diese Referenzwerte aber knapp. RF 32 benötigte 26:36 Minuten für rund 20:28 Minuten Quellmaterial (19,31 fps); die frühere PSYEX-Laufzeit lag laut manueller Zeitangabe über einer Stunde.

Ein separater 15-minütiger CPU-Check ergab rund 92 % CPU-Zeit für HandBrake auf einem 16-Thread-Hybridsystem mit `lp=6`. Ein direkter LP-5-Vergleich und vergleichbare Energiemessungen fehlen. Takt und Stromsparrichtlinie beeinflussen die Laufzeit. LP 6 ist daher ein erprobter Ausgangspunkt, kein Nachweis optimaler Energieeffizienz.

Diese Einzelmessungen sind keine veröffentlichbare, reproduzierbare Benchmark-Suite und nicht mit den synthetischen CI-Tests gleichzusetzen. Ohne Größenanpassung des Videopayloads, visuelle A/B-Prüfung oder weitere Referenzmetriken ist keine generelle Überlegenheit gegenüber PSYEX belegt. RF 32 ist kein erzwungener Encoder-Default. VMAF, PGO/LTO, CPU-Scheduling-Experimente und Langzeittests bleiben ohne belastbare Vergleichsdaten außerhalb der Freigabelogik.

## Quellcodebereitstellung

[Details und Download](SOURCE.md). Ab 8.0 erstellt [`source-bundle.py`](.github/scripts/source-bundle.py) aus den tatsächlich verwendeten Distfiles, dem libdovi-Lockfile, den Registry-Crates und dem exakten Git-Quellstand ein zu beiden Binärhashes passendes Quellarchiv. Quellen werden vor und nach dem unabhängigen Validate-Job und beim Publish überprüft. Die Pins in [`docs/source-inputs.json`](docs/source-inputs.json) nur bei verifizierten Upstream-Änderungen anpassen.

## Automatische Dokumentationspflege

Der [Dokumentationsworkflow](.github/workflows/build-documentation.yml) läuft nach jedem abgeschlossenen Main-Build, auch bei Fehlern. Er liest GitHub-Metadaten, führt keine Build-Artefakte aus und aktualisiert ausschließlich die verwalteten Abschnitte von README und CHANGELOG, die vollständig generierte BUILD-STATUS.md und `docs/build-history.json`.

Release und CI-Lauf werden getrennt ausgewiesen. Verifiziert heißt: erfolgreicher Build, Validate und Publish mit dem exakten Quelltag und eindeutig zugeordneten geprüften Assets; manuelle Wiederherstellungen werden gesondert bezeichnet. Bei Fehler der Dokumentationspflege den Workflow mit `run_id` und optional `attempt` für den abgeschlossenen Main-Lauf manuell starten. Beta-Läufe sind bewusst nicht Teil der automatisch generierten Main-Historie; sie bleiben in Actions nachvollziehbar und werden im Changelog bei relevanten Änderungen verlinkt.
