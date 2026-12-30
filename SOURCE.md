# Zugehöriger Quellcode

Zu jedem veröffentlichten Programmstand gehört der vollständige zugehörige Quellcode. Die Quellcodearchive sind separate Release-Assets, keine installierbaren Programme. GitHubs automatisch erzeugte Source-Code-Archive allein enthalten nicht sämtliche externen Quellen.

## Build 8.0 und neuer

Jeder Release erhält sein eigenes `corresponding-source-….tar.gz`. Der [Release 8.0](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.8.0) enthält ein solches Paket mit 103 verifizierten Quelldateien: 12 gepinnte Originalarchive und 89 Rust-Registry-Pakete sowie die Build-Rezepte und Manifestdateien.

Das Paket wird aus den tatsächlich beim Build verwendeten Quellen erzeugt. [`docs/source-inputs.json`](docs/source-inputs.json) enthält die Pins; die libdovi-Crates werden gegen dessen tatsächlichen Cargo.lock geprüft. Der exakte Git-Quellstand wird ohne Git-Metadaten archiviert. Das Manifest verknüpft Quellcode und SHA-256 beider Programme. Der Build- und der unabhängige Validate-Job prüfen das Archiv; Publish verifiziert die hochgeladenen Bytes vor der Freigabe. Die Prüfsumme des Quellarchivs steht in den jeweiligen Release Notes und in [BUILD-STATUS.md](BUILD-STATUS.md) für den letzten Release.

Ab dem 8.1-Kandidaten aktualisierte Contrib-Archive (dav1d, libdovi und libvpl) samt libdovi-Lockfile. Cargo lädt mit `--locked`; die Anzahl der tatsächlich eingebundenen Crates wird aus dem Lockfile ermittelt und im Manifest geprüft.

Quellpakete mit der GTK-About-Kennung enthalten zusätzlich `generated/essential-build-info.h` und die tatsächliche `release_build`-Nummer im Manifest. Für einen Rebuild mit derselben Anzeige diese Nummer als `RELEASE_BUILD` setzen. Build 8.0 enthält diese Ergänzung noch nicht.

## Historische Builds 2.1, 4.1, 7.1 und 7.3

Das gemeinsame [Quellcodearchiv](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/download/v1.12.0-essential4.3.1-fast-build.7.3/corresponding-source-handbrake-1.12.0-builds-2.1-4.1-7.1-7.3.tar.gz) für PSYEX 2.1/4.1 und Essential 7.1/7.3 ist in allen vier Releases verlinkt.

- 14 gepinnte Originalarchive (HandBrake, beide SVT-Varianten und Contrib-Quellen).
- 89 Rust-Registry-Pakete, gegen den libdovi-Lockfile geprüft.
- Buildskripte, Patches, Workflows, Versions- und Abhängigkeitslisten der jeweiligen Releases; Upstream-Lizenzdateien in den Originalarchiven.
- `SOURCE-INDEX.md`, `sources.json`, `build-recipes.json` und `SHA256SUMS` dokumentieren Herkunft und Integrität.

SHA-256: `c66b8f7665a4bdb727017b6ebe221824faac3c4588d8ed347c0178707d680fec` (89.448.938 Bytes). Die ursprünglichen Binärdateien und Prüfsummen sind unverändert.

## Lizenz und Reproduzierbarkeit

GPL-2.0 ([COPYING](COPYING)); für eingebundene Komponenten gelten deren eigene Lizenzen. Quellpins und Prüfsummen dokumentieren den verwendeten Stand, garantieren aber keine byteidentische Neukompilierung mit anderen Toolchains oder Systembibliotheken. Ubuntu-Systempakete sind separat erfasst und werden nicht als Teil der Binärdateien ausgeliefert.

Fehlende Quellmaterialien bitte privat an den Maintainer melden. Neue Binär-Releases werden erst nach Prüfung des entsprechenden Quellpakets freigegeben.
