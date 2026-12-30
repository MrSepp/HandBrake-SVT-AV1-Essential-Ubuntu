# Changelog

Releases sind über ihre Tags dem jeweiligen Quellstand und CI-Lauf zugeordnet. Dokumentationsänderungen erzeugen keine neuen Binärdateien. Den aktuellen Status, Digests und fehlgeschlagene Prüfschritte zeigt [BUILD-STATUS.md](BUILD-STATUS.md).

## Unreleased

### 8.1-beta.1 — Kandidat, kein Release

- HandBrake-Korrekturen für Batch-Überlauf, Kapitelnummern, ungültige Sprachcodes, Subtitle-EOF-Synchronisierung und MP4/MOV-Movie-Timescale (1000) selektiv auf 1.12.0 zurückportiert.
- dav1d 1.6.0, libdovi 3.5.0 und libvpl 2.18.0 nach Upstream-Pins aktualisiert; Rust-Crates gegen den neuen Lockfile geprüft. Kein Wechsel der Essential-Version und keine neuen QSV-Decoderpfade.
- PQ/HLG verwenden über die HandBrake-API denselben Luminanz-QP-Bias-Default wie das Essential-Frontend (0). SDR und explizite Encoderoptionen bleiben unangetastet.
- Contrib-Smoke-Test nach dem Kompilieren, AV1-Eingabe, Luminanz-QP-Bias und MP4-Timescale als zusätzliche Gates; praktischer SDR-/HDR-Vergleich gegen den gepinnten Release 8.0. RF32/LP6 bleibt der erprobte SDR-Startpunkt. Keine Aussage über einen Geschwindigkeits- oder Qualitätsgewinn bis zur Validierung.


- GTK-About kennzeichnet den inoffiziellen Essential-Fork mit Encoder-Version, Zielplattform und tatsächlicher Build-Nummer. Original-Credits, HandBrake-Version, Lizenz und Website bleiben erhalten. Die Kennung wird nach dem Kompilieren und im zugehörigen Quellpaket geprüft. Keine Änderung an Encoder, Presets oder veröffentlichten Binärdateien.

### Dokumentation (2026-12-27)

- README auf Installation, 1080p-SDR-Startpunkt und technische Eigenschaften konzentriert. Build-Anleitung, Qualitätsnachweis, Quellcode, Beiträge und Sicherheitsmeldungen klar getrennt.
- Build 8.0 als erfolgreich veröffentlichten Stand dokumentiert; Beta- und Stable-Lauf, RF32-Vergleich und Quellcodebereitstellung nachvollziehbar gemacht.
- Keine Änderungen an Encoder, Compilerflags, Build-Workflow, Qualitätsgrenzen, Release-Tags oder veröffentlichten Binärdateien.

## [Build 8.0](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.8.0) — 2026-12-26

HandBrake 1.12.0 · SVT-AV1-Essential 4.3.1-fast · Ubuntu 26.04 amd64.

- Isolierter [Beta-Lauf 8.0-beta.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51941921048) erfolgreich; exakt validierter Commit `e8cbeb5` auf `main` übernommen. Keine weitere Beta nötig.
- [CI-Lauf 11.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51974424219/attempts/1): Build, unabhängige Runtime-Validierung und automatischer Publish vollständig erfolgreich. GUI, CLI, Prüfsummen und zugehöriger Quellcode verifiziert.
- Zusätzliches 1080p-Gate mit RF 30/32/33/34, Preset 4, VQ und LP 6 gegen fest gepinnte 7.3-CLI. XPSNR als diagnostische Metrik ergänzt; bisherige 7.1-Regressionsmatrix unverändert.
- Eingabe, Videopaketgröße und gemessene Qualität bei jedem getesteten RF gegenüber 7.3 unverändert. Kein belegter Performancegewinn; keine Änderung an Encoder- oder Compilerflags. [Messwerte und Grenzen](BUILD.md#build-80-gemessene-regressionsergebnisse).
- Buildbezogenes, automatisch verifiziertes Quellcodepaket aus den tatsächlich verwendeten Quellen. 103 geprüfte Quelldateien; separate Prüfung vor und nach Validate sowie beim Publish. [Quellcodebereitstellung](SOURCE.md).
- Stabile Versionen (`8.0`) werden von isolierten Entwicklungskandidaten (`8.0-beta.N`) getrennt. Nur `main` mit `publish=true` kann nach allen Gates einen Release erzeugen.

### Repository- und Quellcodepflege — 2026-12-26

- Umbenennung in `HandBrake-SVT-AV1-Essential-Ubuntu`. Repository-ID, historische Release-Tags und Artefakte unverändert; historische CI-Links bleiben für die Zuordnung gültig.
- Gemeinsames geprüftes Quellcodearchiv für 2.1, 4.1, 7.1 und 7.3 verlinkt; Programmdateien und Prüfsummen unverändert. Details in [SOURCE.md](SOURCE.md).
- Sicherheitsrichtlinie, Beitragsleitfaden und technische Dokumentation ergänzt. Keine neue Kompilierung ausschließlich für diese Pflege.

### Automatischer Publish: HTTP 403 behoben

- Ursache beim Versuch 9.1: Änderung des Workflow-Baums gegenüber dem Build-Commit während des laufenden Builds; der reguläre Actions-Token konnte den Release-Tag nicht automatisch erzeugen.
- Preflight vergleicht den Workflow-Baum vor dem Build und vor der Tag-Erstellung. Tag erst nach bestandenen Gates exakt auf den geprüften Commit setzen; anschließend Entwurf mit `--verify-tag` anlegen. Keine zusätzlichen Token-Rechte, keine automatischen Build-Trigger.
- Release-Zuordnung anhand des tatsächlichen Git-Tags statt des potenziell abweichenden API-Feldes `target_commitish`.
- [Live-Preflight](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51849176013) erfolgreich: 11 Release-Regressionstests, 7 Dokumentationstests, echte Tag-Erstellung/Entwurf/Upload/Payload-Prüfung mit regulärem Actions-Token; Testobjekte vollständig entfernt. In Build 8.0 erstmals produktiv verifiziert, inklusive automatischer Veröffentlichung.

## [Build 7.3](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.7.3) — 2026-12-25

- CI 9.1: Kompilierung und erweiterte Qualitäts-Gates bestanden; in drei RF30-Szenarien keine SSIM-/PSNR-Abweichung zu 7.1.
- Automatischer Publish und Wiederholungsversuch 9.2 scheiterten mit HTTP 403. Release aus den unveränderten geprüften Artefakten manuell wiederhergestellt, SHA-256, Quellcommit und Latest-Status verifiziert. Kein neuer Build. Ursache und spätere Reparatur siehe oben.
- Praxischeck: RF 32, Preset 4, Tune VQ, `lp=6` als ausgewogener 1080p-SDR-Startpunkt dokumentiert; keine erzwungenen Defaults.

### Build 7.2 — nicht veröffentlicht

- [CI 8.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51838400590): Kompilierung, HLG, HDR10, VFR, Audio, Untertitel und 480-Frame-Test bestanden. Das Qualitäts-Gate brach beim Speichern der ersten Referenz-Messdaten mit `OSError: [Errno 18] Invalid cross-device link` ab. Keine festgestellte Bildqualitätsregression, trotzdem kein Release.
- Fix in 7.3: SSIM-/PSNR-Frameprotokolle dateisystemübergreifend kopieren statt umbenennen; Test der tatsächlichen Dateisystemgrenze und vollständiger Logdateien. Keine Änderung an Encoder oder Qualitätsschwellen.

## [Build 7.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.7.1) — 2026-12-25

Erster erfolgreicher Essential-Release auf Ubuntu 26.04. Wesentliche Änderungen der Integration:

- SVT-AV1-PSYEX 3.0.2-B durch SVT-AV1-Essential 4.3.1-fast ersetzt. 8-/10-Bit-Eingabe, ausschließlich 10-Bit-AV1-Ausgabe; interne ID `svt_av1_10bit` bleibt.
- Separates GTK-Konfigurationsverzeichnis `ghb-essential`; frühere PSYEX-Einstellungen bleiben unabhängig. Encodername und Versionsmeldung aktualisiert; inkompatible PSYEX-Parameter werden abgelehnt.
- Speicher-Ausrichtung von ModeDecisionContext mit gepaarter Allokation/Freigabe korrigiert.
- Fehlende Container-CICP-Werte feldweise aus dem decodierten Bitstream ergänzen; SVT-Zahlen-Locale thread-lokal auf die Parameterverarbeitung begrenzt, GUI- und System-Locale unverändert. HDR10-Test beider Locales inklusive numerischer Mastering- und Content-Light-Metadaten.
- Getrennte Kompilierung und saubere Ubuntu-26.04-Validierung; ABI, GTK, SIMD, Locale, Encode/Decode, HDR10, Film Grain, VFR, AAC-Passthrough und Negativtests. Optimierte SVT-Symbole, GDB-Backtrace und private Diagnose-Artefakte.
- Cache für geprüfte Quellarchive, Compilerobjekte und Rust-Crates. Separate native Programmdateien plus `sha256.txt`.

### Erweiterte Qualitäts-Gates nach 7.1

- Manuell ausgelöste Builds (optional `publish=false`) und unmittelbare ELF-/ABI-Prüfung nach der Kompilierung. Lokaler Clean-Runtime-Preflight vor Main-Push.
- Gepinnte 7.1-CLI mit größenbezogenem SSIM-/PSNR-Vergleich RF 26/30/34, Decoder-Kreuzprüfung libdav1d/libaom, LP 1/6, MP4, HLG, mehrspurigem AAC-Passthrough, SRT, längerem Kurztest und ungültigem Input.
- Qualitätsberichte/Frame-Metriken bei Erfolg und Fehlern; automatische Dokumentationspflege nach Abschluss jedes Main-Builds.

### Frühere Essential-Kandidaten — nicht veröffentlicht

- [CI 6.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51726385118): Build und ABI-/GTK-/SIMD-/Locale-/Film-Grain-Tests bestanden. Fehler in der HDR10-Farbmetadatenübernahme festgestellt; kein Release.
- [CI 5.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51676731643): Migration von PSYEX auf Essential, Kompilierung/Validierung nicht vollständig erfolgreich; kein Release.

## [Build 4.1 / PSYEX 3.0.2-B](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-psyex3.0.2-B-build.4.1) — 2026-12-24

- Zielplattform Ubuntu 26.04 LTS (amd64).
- GTK und CLI als einzelne Binärdateien mit `SHA256SUMS`, kein Programmarchiv nötig.

## [Build 2.1 / PSYEX 3.0.2-B](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-psyex3.0.2-B-build.2.1) — 2026-12-24

- HandBrake 1.12.0 mit festgelegtem PSYEX-Quellstand, Ubuntu 24.04 amd64.
- Versionierte automatische Veröffentlichung des GUI-/CLI-Archivs mit SHA-256-Prüfsumme nach Build und Tests.

## CI-Build-Historie (automatisch, Main)

<!-- build-history:start -->
**Aktueller geprüfter Release (Ausgangsstand):** [v1.12.0-essential4.3.1-fast-build.8.0](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.8.0) — Build, Validate und Publish bestanden; Assets verifiziert.

| GitHub-Lauf | Ergebnis | Build / Validate / Publish | Release |
| --- | --- | --- | --- |
| [11.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51974424219/attempts/1) | bestanden | bestanden / bestanden / bestanden | [v1.12.0-essential4.3.1-fast-build.8.0](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.8.0) (verifiziert) |
| [9.2](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51841356179/attempts/2) | fehlgeschlagen | bestanden / bestanden / fehlgeschlagen | Kein zugeordneter Release |
| [9.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51841356179/attempts/1) | fehlgeschlagen | bestanden / bestanden / fehlgeschlagen | [v1.12.0-essential4.3.1-fast-build.7.3](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.7.3) (manuell veröffentlicht; SHA-256 verifiziert) |
| [8.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51838400590/attempts/1) | fehlgeschlagen | bestanden / fehlgeschlagen / übersprungen | Kein zugeordneter Release |
| [7.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51755748437/attempts/1) | bestanden | bestanden / bestanden / bestanden | [v1.12.0-essential4.3.1-fast-build.7.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.7.1) (verifiziert) |
| [6.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51726385118/attempts/1) | fehlgeschlagen | bestanden / fehlgeschlagen / übersprungen | Kein zugeordneter Release |
<!-- build-history:end -->
