# Changelog

Releases sind über ihre Tags eindeutig dem jeweiligen Quellstand und CI-Lauf zugeordnet. Änderungen an der Dokumentation allein erzeugen keine neuen Binärdateien.

## CI-Build-Historie (automatisch)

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

## 8.0 — Entwicklung (noch nicht veröffentlicht)

- Isolierte Beta-Läufe mit `8.0-beta.N`; der stabile Tag `8.0` wird erst nach grünen Build-/Validate-/Publish-Gates vergeben. Die Version `8.0` ist bis dahin kein Release.
- Praxisnahe RF32/LP6-Prüfung bei 1080p, fest gepinnte 7.3-Referenz und zusätzliche diagnostische XPSNR-Werte. Die ältere 7.1-Regressionsmatrix bleibt erhalten.
- Erforderliches, buildbezogenes Quellcodepaket und dessen separate Prüfung vor Veröffentlichung. Keine experimentellen Encoder- oder Compilerflag-Änderungen ohne belegten Gewinn.

## Quellcode und Repository-Pflege — 2026-12-26

- Geprüftes Quellcodepaket für 2.1, 4.1, 7.1 und 7.3 bereitgestellt und in allen vier Releases verlinkt ([SOURCE.md](SOURCE.md)). Unveränderte Programmdateien und Prüfsummen.
- `SECURITY.md` und `CONTRIBUTING.md` ergänzt, technische Dokumentation bereinigt; Dokumentationsgenerator erkennt das zusätzliche Quellcode-Asset anhand seines verifizierten Digests. Kein neuer Build.

## Repository umbenannt — 2026-12-26

- Neuer Name: `HandBrake-SVT-AV1-Essential-Ubuntu`. Repository-ID, Release-Tags und Artefakte bleiben unverändert.
- CI-Referenzdownload und Dokumentationsgenerator auf den neuen Pfad umgestellt. Historische CI-Links bleiben bei der Release-Zuordnung gültig; die Repository-ID wird zusätzlich geprüft. Kein neuer Build.

## Release-Prozess — Schutz vor HTTP 403 (ohne neuen Programm-Build)

- Ursache: Die Wiederherstellung des manuellen Workflows während CI 9.1 änderte `.github/workflows/ubuntu.yml` gegenüber dem geprüften Quellcommit. GitHub blockiert die implizite Tag-Erstellung mit dem regulären Actions-Token in dieser Konstellation.
- Workflow-Baum vor dem Kompilieren und unmittelbar vor der Tag-Erstellung prüfen. GitHub-Tag erst nach bestandener QA exakt auf den geprüften Commit setzen; Release-Entwurf ausschließlich für den verifizierten Tag erstellen.
- Unveränderte Qualitäts-Gates, keine zusätzlichen Token-Rechte und keine automatischen Build-Trigger. Eigener manuell startbarer Live-Preflight für die Tag-/Entwurfstransaktion ohne Kompilierung.
- Dokumentationszuordnung über den tatsächlich aufgelösten Git-Tag statt des potenziell abweichenden API-Feldes `target_commitish`.
- [Live-Preflight 1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51849176013) erfolgreich: 11 Release-Regressions- und 7 Dokumentationstests, echter GitHub-Actions-Token mit `contents: write`, exakte Tag-Erstellung, Entwurf, Upload und bytegenauer Download; Testobjekte vollständig entfernt, Latest 7.3 und die drei ursprünglichen Assets unverändert. Die endgültige Promotion eines produktiven Releases wurde offline getestet; der Live-Preflight publiziert absichtlich keinen Release.

## [Build 7.3](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-essential4.3.1-fast-build.7.3) — 2026-12-25

- CI 9.1: Kompilierung und sämtliche erweiterten Qualitäts-Gates bestanden. In den drei RF30-Szenarien keine SSIM- oder PSNR-Abweichung zu Build 7.1.
- Automatischer Publish scheiterte mit HTTP 403; auch der isolierte Wiederholungsversuch 9.2 schlug fehl. Release aus den unveränderten geprüften Artefakten manuell wiederhergestellt, SHA-256 von Archiv und allen Release-Assets abgeglichen, Quellcommit und Latest-Status verifiziert. Kein neuer Build.
- Die anschließende Ursachenanalyse hat den Workflow-Wechsel zwischen dem Build-Commit und `main` als Ursache identifiziert; siehe Release-Prozess oben.
- Praxischeck mit 1080p SDR: RF 32, Preset 4, VQ und `lp=6` als Startpunkt dokumentiert. RF 32 war im Vergleich mit RF 30 und RF 34 der ausgewogene Punkt für Größe, gemessene Qualität und Laufzeit; kein geänderter Encoder-Default und kein neuer Build.

### Korrektur des Prüfverfahrens nach CI-Lauf 8.1

- Build 7.2 (CI-Lauf 8.1) kompilierte erfolgreich; HLG, HDR10, VFR, Audio, Untertitel und 480-Frame-Test bestanden. Das Qualitäts-Gate wurde beim Speichern der ersten Referenz-Messdaten durch `OSError: [Errno 18] Invalid cross-device link` abgebrochen, nicht durch eine festgestellte Bildqualitätsregression.
- SSIM-/PSNR-Frameprotokolle werden nun aus dem temporären Container-Dateisystem in das Diagnose-Bindmount kopiert statt umbenannt. Die Regressionstests prüfen die tatsächliche Dateisystemgrenze und vollständige Logdateien.
- Keine Änderung an Encoder, Presets oder Qualitätsgrenzen. Freigabe weiterhin ausschließlich nach vollständiger Prüfung; Ergebnis siehe automatische Build-Historie.

## Qualitäts-Gate — eingeführt nach Build 7.1

- Build und Publish jetzt ausschließlich auf expliziten manuellen Start; optionaler Prüflauf ohne Veröffentlichung.
- Unmittelbare ELF-/ABI-Prüfung nach der Kompilierung und lokales Clean-Runtime-Preflight vor künftigen Pushes.
- Gepinnter CLI-Referenzstand Build 7.1; größenbezogener SSIM-/PSNR-Vergleich (RF 26/30/34) pro Testclip.
- Decoder-Kreuzvergleich libdav1d/libaom, LP 1/6, MP4, HLG, zwei AAC-Spuren, SRT, längerer Kurztest und ungültiges Eingabemedium.
- Qualitätsbericht, Frame-Metriken und Diagnose-Artefakte auch bei erfolgreicher Validierung; unveränderte Release-Assets.
- Tatsächlicher Prüf- und Veröffentlichungsstand: [Build-Historie](BUILD-STATUS.md); keine Vorwegnahme der Testergebnisse.
- Automatische Dokumentationspflege nach Abschluss jedes Main-Builds; kein neuer Programm-Build durch Dokumentationsänderungen.

## HandBrake 1.12.0 / Essential 4.3.1-fast

[CI-Build 5.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51676731643) wurde nicht erfolgreich abgeschlossen; kein Release aus diesem Lauf. Versionsstatus: [Releases](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases).

[CI-Build 6.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/51726385118) kompiliert erfolgreich; ABI-, GTK-, SIMD-, Locale- und Film-Grain-Tests bestanden. Die abschließende HDR10-Prüfung deckte einen Fehler in der HandBrake-Farbmetadatenübernahme auf; Veröffentlichung blockiert.

- Feldweiser Fallback fehlender Container-CICP-Werte aus dem decodierten Video anstelle verfrühter SDR-Standardwerte.
- Thread-lokale C-Zahlen-Locale für SVT-Parameter, einschließlich HDR10-Metadaten; GUI-Sprache bleibt erhalten. HDR10-Prüfung untersucht beide Locales, Pixel- und Farbsignalisierung sowie die numerischen Mastering- und Content-Light-Metadaten.
- Korrektur der Speicher-Ausrichtung von ModeDecisionContext mit gepaarter Allokation/Freigabe in Essential.
- CI: getrennte Kompilierung, saubere Ubuntu-26.04-Laufzeitprüfung, optimierte Encoder-Symbole und Backtrace bei Abstürzen, private Diagnose-Artefakte.
- Erweiterte Release-Gates für ABI, GTK-Fenster, beide SIMD-Pfade, HDR10, Film Grain, tatsächliche VFR-Zeitstempel sowie AAC-Paketinhalt. Prüfung hochgeladener Assets vor Veröffentlichungsfreigabe.
- Cache für geprüfte Quellarchive, Compilerobjekte und Rust-Crate-Archive.
- Wechsel von SVT-AV1-PSYEX 3.0.2-B auf SVT-AV1-Essential 4.3.1-fast bei HandBrake 1.12.0.
- AV1-Ausgabe ausschließlich in 10 Bit; 8- und 10-Bit-Eingaben werden unterstützt. Interne Encoder-ID `svt_av1_10bit` bleibt erhalten.
- Separates GTK-Konfigurationsverzeichnis `ghb-essential`; bisherige PSYEX-Einstellungen bleiben unabhängig.
- Encodername und Versionsmeldung aktualisiert; inkompatible PSYEX-Parameter werden nicht übernommen. SVT-Parser unverändert; HandBrake verwendet für ihn eine thread-lokale C-Zahlen-Locale.
- CI erweitert: Locale-Tests, AV1-Dekodierung, SIMD, Negativtests und MKV/AAC-Passthrough.
- Release-Format: einzelne native Ubuntu-26.04-Binärdateien und `sha256.txt`.

## [1.12.0 / PSYEX 3.0.2-B — Build 4.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-psyex3.0.2-B-build.4.1) — 2026-12-24

- Zielplattform auf Ubuntu 26.04 LTS (amd64) umgestellt.
- GTK und CLI als einzelne Binärdateien mit `SHA256SUMS` veröffentlicht; kein Programmarchiv nötig.

## [1.12.0 / PSYEX 3.0.2-B — Build 2.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/releases/tag/v1.12.0-psyex3.0.2-B-build.2.1) — 2026-12-24

- HandBrake 1.12.0 mit festgelegtem PSYEX-Quellstand, Ubuntu 24.04 amd64.
- Versionierte automatische Veröffentlichung des GUI-/CLI-Archivs mit SHA-256-Prüfsumme nach Build und Tests.
