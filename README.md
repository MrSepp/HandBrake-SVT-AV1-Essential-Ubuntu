# HandBrake mit SVT-AV1-Essential für Ubuntu

Inoffizielle native HandBrake-Builds mit SVT-AV1-Essential für Ubuntu/Xubuntu 26.04 LTS (amd64). Der Encoder unterstützt AV1 in 10 Bit und läuft auf der CPU. GTK-Oberfläche und CLI werden nach erfolgreichem Build als separate Binärdateien veröffentlicht.

[Downloads](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases) · [Changelog](CHANGELOG.md) · [Build und Tests](BUILD.md)

| Komponente | Version |
| --- | --- |
| HandBrake | 1.12.0 |
| SVT-AV1-Essential | 4.3.1-fast |
| Zielsystem | Ubuntu 26.04 LTS, x86-64 |

<!-- build-status:start -->
**Aktueller geprüfter Release (Ausgangsstand):** [v1.12.0-essential4.3.1-fast-build.7.3](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.7.3) — Build und Validate bestanden; manuell veröffentlicht, SHA-256 verifiziert (CI-Publish fehlgeschlagen).

**Letzter dokumentierter CI-Lauf:** [9.2](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51841356179/attempts/2) — fehlgeschlagen. [Prüfstatus und Build-Historie](BUILD-STATUS.md).
<!-- build-status:end -->

## Download und Start

Die verfügbaren Essential-Builds sind unter [Releases](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases) zu finden. Historische Rückfalloption: [PSYEX 3.0.2-B / Build 4.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-psyex3.0.2-B-build.4.1). Der aktuelle CI-Status ist unter [Actions](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions) einsehbar.

Jeder erfolgreiche Essential-Release enthält folgende Programm-Assets:

- `ghb-…-ubuntu26.04-amd64` — GTK-Oberfläche
- `HandBrakeCLI-…-ubuntu26.04-amd64` — Kommandozeile
- `sha256.txt` — SHA-256-Prüfsummen

Für einen Essential-Release die Dateien einer Version in einen eigenen Ordner herunterladen. In diesem Ordner (GUI-Beispiel):

```bash
sha256sum --ignore-missing -c sha256.txt &&
chmod +x ghb-*-essential*-ubuntu26.04-amd64 &&
./ghb-*-essential*-ubuntu26.04-amd64
```

Für die CLI entsprechend den Dateinamen `HandBrakeCLI-…` verwenden. Das zusätzliche [Quellcodepaket](SOURCE.md) dient der GPL-Quellcodebereitstellung, nicht der Installation. Die von GitHub automatisch angebotenen Source-Code-Archive sind ebenfalls keine Programmdateien. Die nativen Programme benötigen Systembibliotheken; siehe [Laufzeitabhängigkeiten](BUILD.md#laufzeitabhängigkeiten).

## 1080p-SDR: bewährter Startpunkt

Für normale 1080p-SDR-Quellen ohne Film-Grain-Synthese hat sich folgender Kompromiss bewährt:

| Videoeinstellung | Wert |
| --- | --- |
| Encoder | AV1 10-bit (SVT-AV1-Essential) |
| Constant Quality | RF 32 |
| Preset / Tune | 4 / VQ |
| Zusätzliche Optionen | `keyint=250:film-grain=0:lp=6` |

RF 32 war im 1080p-SDR-Vergleich der Sweet Spot: bei SSIM und PSNR etwa auf PSYEX-Niveau, deutlich kürzere Laufzeit, allerdings mit größerer Datei. `lp=6` ist die höchste Parallelisierungsstufe dieser Essential-Version, keine Begrenzung auf sechs Kerne. Auf einem getesteten 16-Thread-Hybridsystem erreichte HandBrake damit rund 92 % CPU-Auslastung. Bei Film Grain, HDR oder anderen Auflösungen neu testen. [Messwerte und Testaufbau](BUILD.md#praxischeck-rf-32--lp-6).

## Encoder und Kompatibilität

- Encoder: `AV1 10-bit (SVT-AV1-Essential)` (`svt_av1_10bit`). Auch 8-Bit-Eingabematerial kann verarbeitet werden; die AV1-Ausgabe hat 10 Bit.
- Preset, RF und Tune werden über HandBrake gesteuert. Zusätzliche Encoderparameter sind optional. Essential und PSYEX nutzen unterschiedliche Parameter und Standardwerte.
- Dezimalparameter immer mit Punkt schreiben (z. B. `ac-bias=1.5`). HandBrake verwendet beim Formatieren und Parsen der SVT-Parameter intern eine C-Zahlen-Locale; die Sprache der Oberfläche und die System-Locale bleiben unverändert. Der SVT-Parser selbst bleibt unverändert.
- Die GTK-Konfiguration liegt in `~/.config/ghb-essential` (bei Standard-XDG-Pfaden); frühere PSYEX-Installationen und Flatpak können parallel genutzt werden.
- PSYEX-Releases bleiben als eigene Versionen verfügbar. Alte Jobs nicht mit unveränderten PSYEX-Optionen in Essential übernehmen. Presets einzeln importieren, prüfen und inkompatible Encoderoptionen entfernen. `spy-rd`, `hbd-mds` und ein nicht ganzzahliges `qp-scale-compress-strength` werden in dieser Version nicht unterstützt.

## Releases

Tags: `v<HandBrake>-essential<Encoder>-build.<Build>.<Revision>`. Standardmäßig entspricht die Build-Nummer GitHub-Lauf und -Versuch; ein bewusst angeforderter abweichender Release-Name (wie 7.2) ist über `release_build` möglich. Der CI-Lauf bleibt separat nachvollziehbar. Quellstände und Prüfsummen sind festgelegt. Builds starten ausschließlich manuell über GitHub Actions (kein Push- oder PR-Trigger). Releases werden erst nach sofortiger Binärprüfung, unabhängigen Tests in einer sauberen Ubuntu-26.04-Laufzeitumgebung, Qualitätsvergleich mit Build 7.1 und Prüfung der Release-Assets erzeugt. Die Option `publish` kann für einen reinen Prüflauf deaktiviert werden. Nach jedem abgeschlossenen Main-Build aktualisiert ein eigener Dokumentationsworkflow README, Changelog und Build-Historie (auch bei Fehlern). Er kompiliert nicht erneut. Bestehende veröffentlichte Assets werden nicht überschrieben; ältere PSYEX-Releases bleiben unter ihren bisherigen Tags verfügbar. Builds immer über Actions → Run workflow starten; Workflow-Dateien während eines laufenden Builds nicht verändern. Nach bestandener Validierung wird der unveränderliche Quelltag separat erstellt und überprüft, bevor ein Release-Entwurf angelegt wird. Der optionale manuelle [Release-Preflight](.github/workflows/release-preflight.yml) prüft Tag- und Entwurfsberechtigungen ohne Kompilierung oder Veröffentlichung.

## Herkunft und Lizenz

- [HandBrake](https://github.com/HandBrake/HandBrake/tree/1.12.0)
- [SVT-AV1-Essential](https://github.com/nekotrix/SVT-AV1-Essential/tree/v4.3.1-fgs_hotfix-Essential) und [HandBrake-Integration von nekotrix](https://github.com/nekotrix/HandBrake-SVT-AV1-Essential)
- Historische Vorarbeiten: [kentooo/HandBrake-SVT-AV1-PSYEX](https://github.com/kentooo/HandBrake-SVT-AV1-PSYEX) und [njooobe/HandBrake-SVT-AV1-PSY](https://github.com/njooobe/HandBrake-SVT-AV1-PSY)

Die Buildskripte und Änderungen stehen unter GPL-2.0-only ([COPYING](COPYING)). Für eingebundene Komponenten gelten deren eigene Lizenzen. Die vollständigen Quellmaterialien der bisherigen vier Releases sind in [SOURCE.md](SOURCE.md) dokumentiert. Die jeweiligen Release-Tags dokumentieren die Patches und Buildskripte. Hinweise: [Security](SECURITY.md) · [Contributing](CONTRIBUTING.md).
