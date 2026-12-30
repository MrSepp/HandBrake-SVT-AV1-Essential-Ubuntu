# HandBrake-SVT-AV1-Essential-Ubuntu

Inoffizielle native HandBrake-Builds mit SVT-AV1-Essential für Ubuntu/Xubuntu 26.04 LTS (amd64). AV1-Encoding auf der CPU, mit 10-Bit-Ausgabe. GTK-Oberfläche und CLI werden als separate Binärdateien bereitgestellt.

[Releases](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases) · [CI-Status](BUILD-STATUS.md) · [Changelog](CHANGELOG.md)

<!-- build-status:start -->
**Aktueller geprüfter Release (Ausgangsstand):** [v1.12.0-essential4.3.1-fast-build.8.0](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.8.0) — Build, Validate und Publish bestanden; Assets verifiziert.

**Letzter dokumentierter CI-Lauf:** [11.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51974424219/attempts/1) — bestanden. [Prüfstatus und Build-Historie](BUILD-STATUS.md).
<!-- build-status:end -->

| Komponente | Stand |
| --- | --- |
| HandBrake | 1.12.0 |
| SVT-AV1-Essential | 4.3.1-fast |
| Zielplattform | Ubuntu 26.04 LTS, x86-64 (GLIBC ≤ 2.43) |

## Download und Start

Bei Builds mit der [About-Kennung](fork-about.patch) zeigt Help → About den inoffiziellen HandBrake-Fork, die Essential-Version, Ubuntu-Zielplattform und tatsächliche Build-Nummer. HandBrake-Version, Original-Credits und GPL-Hinweis bleiben erhalten. Build 8.0 enthält noch den ursprünglichen Dialog.

Im [gewünschten Release](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases) die beiden Programmdateien und die Prüfsummendatei herunterladen:

| Datei | Zweck |
| --- | --- |
| `ghb-…-ubuntu26.04-amd64` | GTK-Oberfläche |
| `HandBrakeCLI-…-ubuntu26.04-amd64` | Kommandozeile |
| `sha256.txt` | SHA-256 der beiden Programme |
| `corresponding-source-….tar.gz` | Zugehöriger Quellcode, nicht zur Installation nötig |

Dateien einer Version in einem eigenen Ordner ablegen. Dort zunächst prüfen und dann die gewünschte Anwendung starten:

```bash
sha256sum -c sha256.txt &&
chmod +x ghb-*-essential*-ubuntu26.04-amd64 &&
./ghb-*-essential*-ubuntu26.04-amd64
```

Für die CLI entsprechend `HandBrakeCLI-*-essential*-ubuntu26.04-amd64` verwenden, z. B. mit `--help`. Wenn nur eines der beiden Programme heruntergeladen wurde, `sha256sum --ignore-missing -c sha256.txt` nutzen und prüfen, dass genau dessen Dateiname als `OK` ausgegeben wird.

Die Programme benötigen native [Laufzeitbibliotheken](BUILD.md#laufzeitabhängigkeiten). Es handelt sich nicht um Flatpaks oder vollständig statische Binaries. Andere Ubuntu-Versionen und Distributionen sind nicht validiert.

## Empfohlener Startpunkt für 1080p-SDR

| Videoeinstellung | Wert |
| --- | --- |
| Encoder | AV1 10-bit (SVT-AV1-Essential) |
| Constant Quality | RF 32 |
| Encoder Preset | 4 |
| Encoder Tune | VQ |
| Zusätzliche Optionen | `keyint=250:film-grain=0:lp=6` |

RF 32 ist ein erprobter Kompromiss aus Qualität, Dateigröße und Encoding-Zeit für SDR-Material ohne Film-Grain-Synthese. `lp=6` bezeichnet die höchste Parallelisierungsstufe dieser Essential-Version, nicht sechs CPU-Kerne. Das ist eine Empfehlung, kein erzwungener Encoder-Default. HDR, Grain und andere Auflösungen separat testen. [Messwerte und Grenzen](BUILD.md#praxischeck-rf-32--lp-6).

## Technische Besonderheiten

Für 8.1 werden ausgewählte HandBrake-Fixes, drei Contrib-Updates und ein PQ/HLG-Default zunächst auf einem isolierten Kandidatenzweig geprüft. Der aktuelle veröffentlichte Stand bleibt bis zur Freigabe unverändert. Details: [Changelog](CHANGELOG.md).

- 8- und 10-Bit-Eingaben, AV1-Ausgabe in 10 Bit; interne Encoder-ID `svt_av1_10bit`.
- Essential statisch in HandBrake eingebunden; automatische SIMD-Erkennung zur Laufzeit. Getestet werden auch AVX2, HDR10, HLG und VFR.
- Der SVT-Parser verwendet unverändert seine eigenen Optionen. Dezimalwerte mit Punkt schreiben (etwa `ac-bias=1.5`); die numerische C-Locale wird nur für die SVT-Parameterverarbeitung in HandBrake gesetzt.
- Eigener GTK-Konfigurationspfad `~/.config/ghb-essential` (Standard-XDG-Pfade). PSYEX und Flatpak können parallel installiert bleiben.
- PSYEX-Presets nicht unverändert übernehmen: `spy-rd`, `hbd-mds` und nicht ganzzahliges `qp-scale-compress-strength` werden hier nicht unterstützt. Historische [PSYEX-Builds](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-psyex3.0.2-B-build.4.1) bleiben verfügbar.

## Entwicklung und Qualitätssicherung

Builds werden ausschließlich manuell ausgelöst. Kandidaten werden separat kompiliert und in einer sauberen Ubuntu-26.04-Laufzeitumgebung geprüft; ein stabiler Release entsteht erst nach erfolgreichen Qualitäts- und Veröffentlichungsprüfungen. Kein Build durch einen Push oder eine Änderung der Dokumentation.

| Dokument | Inhalt |
| --- | --- |
| [BUILD.md](BUILD.md) | Build, Abhängigkeiten, Patches, CI, Tests und Messmethodik |
| [BUILD-STATUS.md](BUILD-STATUS.md) | Automatisch erfasste Main-Builds, Release-SHA und Asset-Digests |
| [CHANGELOG.md](CHANGELOG.md) | Änderungen und bekannte frühere Fehler |
| [SOURCE.md](SOURCE.md) | Quellcodebereitstellung, Lizenzen und Provenienz |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Beiträge und lokale Vorprüfung |
| [SECURITY.md](SECURITY.md) | Sicherheitsmeldungen und Supportumfang |

## Herkunft und Lizenz

Dieses Projekt ist unabhängig von HandBrake und SVT-AV1-Essential. Quellstände und Integrationsgrundlagen:

- [HandBrake 1.12.0](https://github.com/HandBrake/HandBrake/tree/1.12.0)
- [SVT-AV1-Essential](https://github.com/nekotrix/SVT-AV1-Essential/tree/v4.3.1-fgs_hotfix-Essential) und [HandBrake-Integration von nekotrix](https://github.com/nekotrix/HandBrake-SVT-AV1-Essential)
- Historische Vorarbeiten: [HandBrake-SVT-AV1-PSYEX](https://github.com/kentooo/HandBrake-SVT-AV1-PSYEX) und [HandBrake-SVT-AV1-PSY](https://github.com/njooobe/HandBrake-SVT-AV1-PSY)

Buildskripte und Änderungen: GPL-2.0-only ([COPYING](COPYING)). Eingebundene Komponenten unterliegen ihren jeweiligen Lizenzen. Zugehöriger Quellcode und Build-Rezepte werden separat mit den Releases bereitgestellt; siehe [SOURCE.md](SOURCE.md).
