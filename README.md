# HandBrake-SVT-AV1-Essential-Ubuntu

Native, inoffizielle HandBrake-Builds für Ubuntu 26.04 LTS (amd64). SVT-AV1-Essential statt regulärem SVT-AV1, statisch eingebunden. Fokus: AV1-Qualität, kompakte Dateien und stabiler CPU-Encode.

[Downloads](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases) · [Changelog](CHANGELOG.md) · [Build-Status](BUILD-STATUS.md)

<!-- build-status:start -->
**Validierter Release:** [v1.12.0-essential4.3.1-fast-build.8.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.8.1) — Build, Validate und Publish bestanden; Assets verifiziert.

**CI:** [13.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/52741789946/attempts/1) — bestanden. [Details](BUILD-STATUS.md).
<!-- build-status:end -->

| HandBrake | Encoder | Plattform |
| --- | --- | --- |
| 1.12.0 | SVT-AV1-Essential 4.3.1-fast | Ubuntu/Xubuntu 26.04, x86-64 |

## Start

GUI (`ghb-…`) und/oder `HandBrakeCLI-…` sowie `sha256.txt` aus demselben Release herunterladen. Im Download-Ordner:

```bash
sha256sum --ignore-missing -c sha256.txt &&
chmod +x ghb-*-essential*-ubuntu26.04-amd64 &&
./ghb-*-essential*-ubuntu26.04-amd64
```

Nur bei erfolgreicher Prüfsumme starten. Für die CLI entsprechend den Dateinamen von `HandBrakeCLI` verwenden. [Laufzeitbibliotheken](BUILD.md#laufzeitabhängigkeiten); kein Flatpak.

## 1080p-SDR: empfohlene Einstellungen

| Encoder | RF | Preset | Tune |
| --- | ---: | ---: | --- |
| AV1 10-bit (SVT-AV1-Essential) | 32 | 4 | VQ |

```
keyint=250:film-grain=0:lp=6
```

RF 32 ist ein Startpunkt für SDR ohne Grain-Synthese. `lp=6` ist die höchste Parallelisierungsstufe, nicht die Zahl der Kerne. HDR und Grain separat beurteilen.

## Hinweise

- 8-/10-Bit-Input, 10-Bit-AV1-Output; automatische SIMD-Wahl.
- Eigenes GTK-Profil: `~/.config/ghb-essential` (XDG-Pfade).
- Ab 8.1 stehen Fork, Encoder-Version und Build-Nummer im About-Dialog.
- PSYEX-Optionen wie `spy-rd`, `hbd-mds` und nicht ganzzahliges `qp-scale-compress-strength` nicht übernehmen. Dezimalwerte mit Punkt schreiben.

[Build und Tests](BUILD.md) · [Quellcode](SOURCE.md) · [Mitwirken](CONTRIBUTING.md) · [Security](SECURITY.md)

## Upstream

[HandBrake](https://github.com/HandBrake/HandBrake) · [SVT-AV1-Essential](https://github.com/nekotrix/SVT-AV1-Essential) · [Essential-Integration](https://github.com/nekotrix/HandBrake-SVT-AV1-Essential)

Historische Vorarbeiten: [HandBrake-SVT-AV1-PSYEX](https://github.com/kentooo/HandBrake-SVT-AV1-PSYEX), [HandBrake-SVT-AV1-PSY](https://github.com/njooobe/HandBrake-SVT-AV1-PSY).

GPL-2.0-only ([COPYING](COPYING)); eingebundene Bibliotheken unter ihren jeweiligen Lizenzen.
