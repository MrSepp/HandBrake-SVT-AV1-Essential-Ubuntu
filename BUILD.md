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

[Ubuntu-Workflow](.github/workflows/ubuntu.yml): ausschließlich manueller Start per `workflow_dispatch` (Actions → HandBrake Essential Ubuntu → Run workflow). Pushes auf `main` und Pull Requests lösen keinen Build aus. Die optionale Eingabe `release_build` benennt den Release unabhängig von der GitHub-Laufnummer (z. B. `8.0`); leer bedeutet Lauf.Versuch. Für Vorabprüfungen von 8.0: Branch `candidate/8.0`, `release_build=8.0-beta.1` (für jeden neuen Kandidaten fortlaufend), `publish=false`. Beta-Kandidaten erzeugen keine öffentlichen Releases oder Release-Tags. Erst nach bestandener unabhängiger Validierung darf ein Kandidatencommit auf `main` übernommen und mit `release_build=8.0` veröffentlicht werden. Der stabile Tag entsteht erst nach grünen Gates.

Nur ein erfolgreicher manueller Build auf `main` mit aktivierter Option `publish` kann einen Release veröffentlichen; `publish=false` führt alle Prüfungen ohne Veröffentlichung aus.

Direkt nach der Kompilierung prüft `post-compile.sh` ELF-Architektur, dynamische Auflösung, unbeabsichtigte SVT-Abhängigkeiten, RPATH/RUNPATH und ausführbaren Stack. Erst anschließend wird der private Kandidat mit SHA-256 erzeugt. Der separate Validate-Job prüft die unveränderten Binärdateien im offiziellen Ubuntu-26.04-Container (verwendeter Image-Digest im CI-Log), zunächst nur mit Laufzeitpaketen und danach mit Testwerkzeugen. Fehlende Bibliotheken werden vor der Installation von Entwicklungs- oder Testpaketen erkannt. Ein Validierungsfehler erzeugt keinen Release; Kandidat und Diagnosen werden zeitlich begrenzt als private CI-Artefakte aufbewahrt.

[`test.sh`](test.sh) fordert:

- x86-64-ELF, ausführbare Dateien, vollständige dynamische Auflösung und statische SVT-Verlinkung; GLIBC-Anforderung höchstens 2.43, keine RPATH/RUNPATH-Einträge oder AVX-512-ISA-Mindestanforderung;
- GTK-Hilfe und sichtbares Fenster unter Xvfb, CLI-Version, Essential-Versions- und SIMD-Meldung;
- vollständige 10-Bit-AV1-Encodes/Decodes aus 8- und 10-Bit-Eingaben unter C- und deutscher Locale, jeweils automatische SIMD-Erkennung und AVX2;
- gültige Dezimaloption unter C- und deutscher Locale sowie Ablehnung inkompatibler Optionen;
- Film-Grain-Signalisierung, HDR10-Farbraum, Transferfunktion, Primärfarben und numerische statische HDR-Metadaten unter beiden Locales;
- MKV mit 1920 × 1022, VFR-Zeitstempeln, RF 30, Preset 4, AAC-Passthrough (Paketinhalt) und vollständiger Dekodierung.

Der numerische SVT-Parser selbst bleibt unverändert. HandBrake begrenzt die C-Zahlen-Locale auf die SVT-Parameterverarbeitung. Der deutsche CLI-Test aktiviert `setlocale` nur im Testprozess. Bei einem Signalabsturz wird der betroffene Test unter GDB zu Diagnosezwecken wiederholt; optimierte SVT-Symbole bleiben erhalten. Zusätzlich: HLG (Container und decodierte Frames), zwei AAC-Passthrough-Spuren inklusive Paketinhalt, eingebettete SRT-Untertitel, 20 Sekunden 720p (480 Frames) und ein Negativtest mit ungültiger Mediendatei. Nicht abgedeckt: interaktive Bedienung, QSV auf realer Hardware, HDR10+- und Dolby-Vision-Dynamikmetadaten, vollständige Untertitel-/Audioformatmatrix und stundenlange Stabilität.

Vor der Kompilierung (bei aktiviertem Publish) und erneut unmittelbar vor der Veröffentlichung prüft der Workflow den Ziel-Commit und den Baum `.github/workflows/` gegen den aktuellen Main-Stand. Bei abweichenden Workflow-Dateien kann der normale GitHub-Actions-Token einen neuen Tag für den älteren Commit verweigern (HTTP 403). Builds deshalb ausschließlich per manuellem Dispatch starten, nicht durch temporäre Push-Trigger; laufende Workflow-Dateien nicht verändern. Ein vorhandener, exakt passender Lightweight-Tag ist zulässig; fremde oder abweichende Tags werden nie verschoben.

Der Publish-Job prüft die getesteten Dateien, erstellt **erst nach erfolgreicher Validierung** den exakten Lightweight-Tag, kontrolliert dessen Commit und erstellt den Entwurf mit `gh release create --verify-tag` ohne implizites `target_commitish`. Er lädt die drei Programm-Assets und das separat verifizierte Quellcodepaket hoch, verifiziert deren exakte Namen und Bytes und veröffentlicht den Entwurf erst dann. Danach werden Tag und Assets nochmals geprüft. Veröffentlichte Assets werden nicht ersetzt; ein älterer erneut ausgeführter Lauf darf einen neueren Release nicht als „Latest“ verdrängen.

Der separate manuelle Workflow [Release permission preflight](.github/workflows/release-preflight.yml) führt die Offline-Regressionstests aus und prüft dann den echten GitHub-Actions-Token mit einem eindeutig benannten temporären Tag, einem unveröffentlichten Entwurf und einer kleinen Prüffile. Er vergleicht den Download bytegenau, entfernt die eigens erzeugten Testobjekte und kontrolliert, dass »Latest« unverändert ist. Er kompiliert und veröffentlicht nichts. Bei einem blockierten Release mit bereits verifizierten Artefakten darf ein Repository-Berechtigter den exakt geprüften Commit-Tag anlegen und ausschließlich den fehlgeschlagenen Publish-Job erneut starten; keinesfalls auf den neuesten Main-Commit umtaggen oder QA umgehen.


## Qualitäts-Gate und lokale Freigabe vor einem künftigen Push

Für Änderungen an Encoder/Build-Logik zunächst einen frischen Kandidaten kompilieren und denselben unabhängigen Runtime-Gate wie CI ausführen. Voraussetzung: Ubuntu 26.04 amd64, Build-Abhängigkeiten, Docker und authentifiziertes GitHub CLI mit Leserecht für das Repository.

```bash
# Erst nach Freigabe zum Kompilieren. Vorhandene candidate/ und diagnostics/ vorher archivieren.
bash build.sh --compile-only
bash .github/scripts/preflight.sh
```

Der Preflight startet keinen GitHub-Workflow, pusht nichts und veröffentlicht kein Release. Er setzt einen gerade aus dem aktuellen Quellstand kompilierten Kandidaten voraus. Erst nach grüner Prüfung im lokalen Entwicklungsworkflow pushen; ein Git-Ref-Update über die API kann diesen lokalen Prozess technisch umgehen. CI prüft immer die im Lauf kompilierten Dateien erneut.

Der aktuell geprüfte Release in [BUILD-STATUS.md](BUILD-STATUS.md) ist der praktische Ausgangsstand für neue Änderungen. Die CI-Vergleichsreferenz bleibt bewusst separat: [Build 7.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.7.1); `reference.sh` lädt exakt dessen CLI und gleicht sie mit dem im Repository festgehaltenen SHA-256-Digest ab. Nicht automatisch auf Latest umstellen.

`tests/quality.py`:

- Verlustfreie synthetische Testsequenzen: Bewegung, reproduzierbares Rauschen/Textur und dunkler 10-Bit-Farbverlauf. Je 120 Frames, 640 × 360, 24 fps.
- Preset 4, Tune VQ, Film-Grain-Synthese aus, RF 26/30/34, LP automatisch. Referenz und Kandidat kodieren dieselben Eingaben; Ausgabegröße wird aus Videopaket-Bytes bestimmt.
- Decoder-Kreuzprüfung (libdav1d und libaom-av1): pixelidentische dekodierte Frame-Hashes bei Film Grain aus, korrekte Frameanzahl und 10-Bit-Geometrie.
- Qualitätsvergleich pro Clip auf der Referenzgröße RF 30 über Interpolation in logarithmischen Videopaketgrößen. Ist diese Größe nicht im Kandidatenbereich, blockiert der Test eine ungeprüfte Extrapolation.
- Anfängliche Regressionstoleranzen: SSIM-Mittelwert 0,010; SSIM des unteren 5%-Quantils 0,025; mittlerer PSNR 1,0 dB. Größere Verluste oder fehlende Messungen blockieren eine Veröffentlichung. Dies sind noch nicht kalibrierte Alarmgrenzen, keine Garantie wahrnehmungsgleicher Qualität.
- MP4-Encodes mit LP 1 und 6, Decoder- und Metrikprüfung. Dokumentation der tatsächlichen Laufzeit, CPU-Zeit und maximalen RSS pro Encode. Shared-CI-Messungen sind nicht als harte Performance-Schwelle oder Energiemessung geeignet.
- `quality-report.json`, Einzelbildmetriken, Encoder-Logs und Toolchain-/ABI-Diagnosen bleiben bei Erfolg wie Fehlschlag für 14 Tage als private Artefakte verfügbar. Die Frameprotokolle werden dateisystemübergreifend in das Diagnose-Bindmount kopiert (Regressionstest auf zwei getrennten Dateisystemen); ein Kopierfehler blockiert weiterhin die Veröffentlichung.

Als zusätzlicher 8.0-Gate: synthetische 1080p-SDR-Sequenz, RF 30/32/33/34, Preset 4, VQ, LP 6; überprüfte Referenz ist Build 7.3. SSIM/PSNR auf der Videopaketgröße der RF32-Referenz blockieren Regressionen, XPSNR (Luma, Einzelbildmittel) wird zunächst diagnostisch erfasst. Die vorhandenen 7.1-Gates bleiben unverändert. VMAF, CPU-Effizienz, LTO/PGO, Langzeittests und andere experimentelle Änderungen sind nicht Bestandteil dieses Kandidaten: erst belastbare Messungen rechtfertigen eine Integration. Encoderparameter, Presets und Compilerflags bleiben unverändert.


## Praxischeck: RF 32 / LP 6

Ein Vergleich derselben 1080p-SDR-Quelle mit Build 7.3, Preset 4, VQ, `keyint=250:film-grain=0:lp=6` ergab bei RF 32 rund 12,6 % weniger Dateigröße als bei RF 30. Im Vergleich zum früheren PSYEX-Encode lag das mittlere SSIM leicht höher und der gepoolte PSNR praktisch gleichauf, bei rund 25 % größerer Gesamtdatei. RF 34 war kleiner, verfehlte aber diese Referenzwerte knapp. RF 32 benötigte 26:36 Minuten für rund 20:28 Minuten Quellmaterial (19,31 fps); die frühere PSYEX-Laufzeit lag laut manueller Zeitangabe über einer Stunde.

Ein separater 15-minütiger CPU-Check zeigte mit `lp=6` rund 92 % CPU-Zeit für HandBrake auf einem 16-Thread-Hybridsystem. Die Takt- und Stromsparrichtlinie beeinflusst die Laufzeit; ein direkter Leistungsvergleich mit LP 5 und vergleichbare Energiemessungen fehlen. Deshalb ist LP 6 ein erprobter Ausgangspunkt, kein Beweis optimaler Energieeffizienz.

Die Zahlen beschreiben einen einzelnen SDR-Praxisvergleich, keine allgemeine Rate-Distortion-Kurve. Weder bei identischem Videopayload noch mit visueller A/B-Prüfung oder VMAF wurde eine generelle Überlegenheit gegenüber PSYEX nachgewiesen. Die [CI-Qualitätsgates](#qualitäts-gate-und-lokale-freigabe-vor-einem-künftigen-push) bleiben vom Praxischeck unabhängig. Kein Wechsel der im Encoder festgelegten Defaults.

## Quellcodebereitstellung

Für alle vier veröffentlichten Builds ist der geprüfte Quellcode inklusive Build-Rezepten in [SOURCE.md](SOURCE.md) verlinkt. Ab 8.0 prüft `source-bundle.py` die beim Build tatsächlich genutzten Distfiles gegen `docs/source-inputs.json`, den libdovi-Lock und alle darin gepinnten Registry-Crates. Das Quellpaket enthält den exakten (metadatenfreien) Git-Archivstand und ist mit den beiden kompilierten Binärhashes verknüpft. Es wird vor und nach dem Runtime-Gate verifiziert und separat in den Release-Entwurf hochgeladen; eine fehlende oder veränderte Quelle blockiert den Release. Bei Upstream-Änderungen die Pins nach Prüfung aktualisieren. Keine neuen Programm-Assets oder Benchmarks allein für die Dokumentationspflege.

## Automatische Dokumentationspflege

Der separate [Dokumentationsworkflow](.github/workflows/build-documentation.yml) startet nach jedem abgeschlossenen HandBrake-Build von `main`, unabhängig vom Erfolg. Er liest ausschließlich GitHub-Lauf-, Job- und Release-Metadaten, führt keine Kandidaten oder heruntergeladenen Artefakte aus und aktualisiert:

- `README.md`: aktueller geprüfter Release als Ausgangsstand (oder ausdrücklich unverifizierter Latest) und letzter dokumentierter CI-Lauf.
- `CHANGELOG.md`: geprüfter Release als Ausgangsstand und persistente, nach Lauf/Versuch deduplizierte Build-Historie.
- [BUILD-STATUS.md](BUILD-STATUS.md): Prüfstatus pro Job, Fehlerstufen, Release-Assets, Digests und Links.
- `docs/build-history.json`: maschinenlesbare Build-Historie.

Ein Release wird nur als vollständig CI-verifiziert ausgewiesen, wenn Build, Validate und Publish mit Erfolg abgeschlossen und die veröffentlichten Assets eindeutig dem Lauf und Quellstand zugeordnet wurden. Ein fehlgeschlagener oder reiner Prüflauf wird nicht als erfolgreicher Release ausgegeben. Die drei Programm-Assets werden weiterhin exakt geprüft; das separat dokumentierte Quellcodepaket wird über Namen, Größe und SHA-256 identifiziert (siehe [SOURCE.md](SOURCE.md)). Der Dokumentationsworkflow pusht nur die genannten Dokumentationsdateien; dadurch startet kein neuer HandBrake-Build. Bei einem Fehler in der Dokumentationspflege den Workflow manuell mit der abgeschlossenen Run-ID und optional der Attempt-Nummer starten.
