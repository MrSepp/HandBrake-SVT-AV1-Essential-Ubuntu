# Changelog

[Releases](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases) · [CI-Historie und Digests](BUILD-STATUS.md)

## 8.1 — Release-Lauf

[Beta 8.1-beta.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/52726758938) bestanden; [Stable CI #13](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/52741789946) gestartet.

- dav1d 1.6.0, libdovi 3.5.0, libvpl 2.18.0.
- HandBrake-Fixes: Batch-Scan, Kapitel, Sprachcode, Subtitle-EOF, MP4/MOV-Timescale 1000.
- PQ/HLG-Luminanz-QP-Bias auf Essential-Default 0 gesetzt; SDR und explizite Werte unverändert.
- About zeigt Fork, Encoder und Build-Nummer.
- AV1-Input, Dolby-Vision-C-API, HDR/MP4-Gates; SDR und PQ gegen 8.0. Beta: RF32/LP6 identische SDR-Größe und -Metriken, 105 verifizierte Quelldateien.

## [8.0](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.8.0) — 2026-12-26

- [Beta](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51941921048) und [Stable](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51974424219) bestanden.
- 1080p RF30/32/33/34, LP6, XPSNR; identische SDR-Messwerte zu 7.3.
- Buildbezogenes Quellarchiv (103 Dateien); automatische Veröffentlichung nach Wiederherstellung der Tag-Rechte.
- Repo umbenannt, historische Releases behalten, separate Beta-Versionen.

## [7.3](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.7.3) — 2026-12-25

- Erweiterte Qualitäts-Gates; RF32/LP6 als SDR-Startpunkt.
- CI-Publish HTTP 403 (Workflow-Baum während Build geändert); manuell aus geprüften Artefakten veröffentlicht. In 8.0 behoben.
- 7.2 scheiterte am dateisystemübergreifenden Verschieben von Metriklogs; in 7.3 korrigiert.

## [7.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.7.1) — 2026-12-25

- PSYEX → Essential 4.3.1-fast, Ubuntu 26.04, 10-bit, eigenes GTK-Profil.
- SVT-Alignment, HDR-CICP und Zahlen-Locale korrigiert.
- Native GUI/CLI, SHA-256, isolierte Runtime-Tests und CI-Diagnosen.
- Kandidaten 5.1/6.1 nicht veröffentlicht (Build/HDR-Metadaten).

## Frühere PSYEX-Builds

- [4.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-psyex3.0.2-B-build.4.1) — 2026-12-24: Ubuntu 26.04, separate Binaries.
- [2.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-psyex3.0.2-B-build.2.1) — 2026-12-24: Ubuntu 24.04, erster PSYEX-Release.

<!-- build-history:start -->
**Validierter Release:** [v1.12.0-essential4.3.1-fast-build.8.0](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.8.0) — Build, Validate und Publish bestanden; Assets verifiziert.

**CI:** [11.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51974424219/attempts/1) — bestanden. [CI-Historie](BUILD-STATUS.md).
<!-- build-history:end -->
