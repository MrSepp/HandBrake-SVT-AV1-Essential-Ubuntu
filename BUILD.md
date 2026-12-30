# Build und Tests

## Lokaler Build

Ubuntu 26.04 amd64, Rust Stable/Cargo und Internetzugriff. Im Repo:

```bash
sudo apt-get update
xargs sudo apt-get install -y --no-install-recommends < dependencies.txt
sudo locale-gen de_DE.UTF-8
JOBS=4 bash build.sh
```

Ergebnis: `dist/ghb`, `dist/HandBrakeCLI`. Vorhandenes `dist/` vorher umbenennen. `JOBS` (max. 6) betrifft nur die Kompilierung; `ARCHIVES` kann auf geprüfte Quellarchive zeigen. `RELEASE_BUILD` steuert die About-Kennung (Default: `local`).

## Laufzeitabhängigkeiten

```bash
sudo apt-get update
xargs sudo apt-get install -y --no-install-recommends < runtime-dependencies.txt
```

Bei Startproblemen `ldd` auf die betroffene Binärdatei anwenden. Keine anderen Distributionen validiert; kein Desktop-Installer.

## Integration

Quellpins: [versions.env](versions.env), [source-inputs.json](docs/source-inputs.json). [prepare.sh](prepare.sh) prüft Archive und HandBrake-Commit; alle Patches ohne Fuzz.

| Patch | Aufgabe |
| --- | --- |
| [essential.patch](essential.patch) | Essential 10-bit (SVT statisch), Encoder-ID, GTK-Profil, strikte Optionsprüfung |
| [svt-alignment.patch](svt-alignment.patch) | Alignment des ModeDecisionContext |
| [hdr-metadata.patch](hdr-metadata.patch) | Fehlende CICP-Werte, thread-lokale Zahlen-Locale |
| [hdr-luminance.patch](hdr-luminance.patch) | PQ/HLG: Default-Bias 0; SDR 10 und explizite Werte unverändert |
| [upstream-fixes.patch](upstream-fixes.patch) | Batch-Scan, Kapitel, Sprachcode, Subtitle-EOF, MP4/MOV-Timescale |
| [contrib-updates.patch](contrib-updates.patch) | dav1d 1.6.0, libdovi 3.5.0, libvpl 2.18.0 |
| [fork-about.patch](fork-about.patch) | Fork- und Build-Kennung in GTK |

GTK, QSV und libdovi aktiviert; NVENC/NVDEC und LTO aus. SIMD zur Laufzeit, kein AVX-512-Minimum. Cache für Quellen, Rust-Crates und Compilerobjekte.

## Lokale Vorprüfung

Mit Docker, Ubuntu 26.04 und authentifiziertem `gh` (Repo-Leserecht):

```bash
bash build.sh --compile-only
bash .github/scripts/preflight.sh
```

Vorhandene `candidate/` und `diagnostics/` vorher archivieren. Bei gesetztem `RELEASE_BUILD` dieselbe Nummer für beide Befehle verwenden. Alternativ isolierter Beta-Branch.

## CI / Release

[Actions → HandBrake Essential Ubuntu](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/workflows/ubuntu.yml). Start nur manuell.

| | Beta | Stable |
| --- | --- | --- |
| Branch | `candidate/<Version>` | `main` |
| release_build | z. B. `8.2-beta.1` | `8.2` |
| publish | false | true |

1. Build: Offline-Tests, Kompilierung, ABI/Contrib/About und Quellarchiv prüfen.
2. Validate: dieselben Binärdateien in sauberem Ubuntu-26.04-Container testen.
3. Publish: nur nach erfolgreichen Gates; exakter Quelltag, Entwurf, Upload, Bytevergleich, Freigabe und erneute Prüfung.

Beta erst nach bestandener Validierung nach `main` übernehmen. Keine Überschreibung veröffentlichter Assets/Tags. Workflow-Dateien während eines Releases nicht ändern (Tag-Rechte/HTTP 403). Bei Publish-Fehler nur den exakten, geprüften Commit taggen und fehlgeschlagenen Publish-Job wiederholen; keine Gates umgehen. [Permission-Preflight](.github/workflows/release-preflight.yml) prüft die Tag-/Upload-Rechte ohne Build.

## Qualitätsprüfung

[test.sh](test.sh), [quality.py](tests/quality.py), [post-compile.sh](.github/scripts/post-compile.sh), [check-contrib.sh](.github/scripts/check-contrib.sh)

- ELF/ABI (GLIBC ≤ 2.43), ldd, kein RPATH/RUNPATH, non-executable Stack; GTK/Xvfb + CLI.
- 8/10-Bit-AV1, AV1-Input, AVX2/Auto-SIMD, Film Grain, HDR10/HLG, PQ/HLG-Bias und deutsche Zahlen-Locale.
- MP4/MKV, 1000er MP4-Timescale, VFR, AAC-Passthrough, SRT; Decode mit libdav1d/libaom und LP 1/6.
- libdovi-C-API: Profil 7 → 8.1, AV1-T.35-Roundtrip und ungültiger Input.
- 480-Frame-Test und Negativtests; GDB bei Signalabsturz.

Vergleich mit per SHA-256 gepinnter CLI ([reference.sh](.github/scripts/reference.sh)):

| Test | RF | Referenz im 8.1-Release-Lauf |
| --- | --- | --- |
| 640×360 SDR | 26/30/34, LP auto | 7.1 |
| 1080p SDR | 30/32/33/34, LP 6 | 8.0 |
| HDR-PQ | 26/30/34, LP auto | 8.0 |

Preset 4, VQ, Grain aus. Vergleich bei gleicher Videopayload (logarithmische Interpolation, keine Extrapolation). Alarmgrenzen: SSIM-Mittel −0,010; SSIM-p05 −0,025; PSNR −1 dB. RF32-Payload max. +5 %. XPSNR, CPU-/Walltime und RSS diagnostisch.

[8.1-beta.1](https://github.com/MrSepp/HandBrake-SVT-AV1-Essential-Ubuntu/actions/runs/52726758938): SDR bei allen vier RF-Stufen identische Größen und Metriken zu 8.0; PQ-PSNR-Abweichung am Referenzpayload −0,004 dB. RF32: 3.595.060 Bytes, SSIM 0,960335, PSNR 42,346 dB, XPSNR 32,962 dB. Keine belastbare Geschwindigkeitsaussage vom CI-Runner.

Grenzen: keine realen QSV-/interaktiven GUI-Tests, keine vollständige DV/HDR10+-Matrix, keine Langzeit-/Energiemessung. Reports und Diagnosen (14 Tage) im jeweiligen CI-Lauf.

[Quellcode](SOURCE.md) · [Build-Status](BUILD-STATUS.md)

Der Dokumentationsworkflow erfasst abgeschlossene Main-Läufe ohne Rebuild. Bei Bedarf [manuell](.github/workflows/build-documentation.yml) mit `run_id` und optional `attempt` ausführen.
