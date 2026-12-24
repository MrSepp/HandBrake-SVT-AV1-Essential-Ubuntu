# Umstellung auf Essential – 24.12.2026

## Codebasis
- HandBrake 1.12.0, d565485; Essential 4.3.1-fast, Release-Tag v4.3.1-fgs_hotfix-Essential.
- Geprüfte Quellarchive mit SHA-256; kein ungebundener Branch. Ubuntu 26.04 amd64, statische SVT-Verlinkung, Intel QSV und Dolby Vision bleiben erhalten. Keine PSYEX-Quellcode- oder ABI-Abhängigkeiten.
- Die Archiv-/Patchauswahl folgt dem [Essential-HandBrake-Projekt](https://github.com/nekotrix/HandBrake-SVT-AV1-Essential/blob/main/patches/0005-change-repo-url.patch). Die alte vanilla A02-PD0-Korrektur kann entfallen: Essential bindet die passenden Neighbor-Arrays bereits dann, wenn Source-Sample-Verarbeitung sie benötigt, auch bei übersprungener Intra-Suche. A01 lässt sich ohne Fuzz anwenden.
- Die interne 10-Bit-Encoder-ID, numerische Presets, Standard-Tunes und Kapitelbehandlung von HandBrake bleiben erhalten. Die 8-Bit-Ausgabe wird gemäß upstream entfernt; 8-Bit-Eingaben funktionieren mit 10-Bit-Ausgabe. Nur die Anzeige, Versionsmeldung, Lizenz-konforme Quellintegration und separater GUI-Konfigurationsordner werden angepasst. Die bisherige strikte Prüfung ungültiger Optionen bleibt bestehen.

## Gemeldeter Abbruch und Locale
Im Nutzerlog brach die Initialisierung am Parameter `qp-scale-compress-strength: 1.5` ab. Der direkte Test mit der lokal kompilierten PSYEX-Bibliothek bestätigte die Ursache: unter C.UTF-8 akzeptiert sie 1.5, unter de_DE.UTF-8 nicht. Essential definiert diesen Parameter als Integer; 1.5 ist dort stets ungültig, 1 ist gültig. `spy-rd=1` und `hbd-mds=1` werden von Essential über die Library-Parameter-API nicht akzeptiert. Ein anderer Essential-Parameter, `ac-bias=1.5`, bestätigt die weiterhin locale-abhängige Fließkommaparsung. Auf Nutzerwunsch bleibt der Parser unverändert. Die Standardempfehlung enthält nur Integer-Parameter. Für andere gültige Dezimalparameter die GUI mit `LC_ALL=C.UTF-8` starten. Dies verändert nicht die System-Locale.

## Vergleichstest (lokal, nicht auf Transcode-Bot)
27 Encodes von drei kurzen 1080p-Testsequenzen der [Xiph-Testbibliothek](https://media.xiph.org/video/derf/), AVX2, 10-bit, VQ, überwiegend P4. 72 Frames je Sequenz. SSIMULACRA2 auf sechs abgetasteten Frames je Encode. Unterschiedliche LTO-Einstellungen, EPYC-Testhost, kein Stromverbrauchstest.

| Encoder | Gesamtbytes bei RF30 | Laufzeit | CPU-Zeit | Peak RSS |
|---|---:|---:|---:|---:|
| PSYEX 3.0.2-B | 4087097 | 40,96 s | 240,50 s | 1614 MiB |
| Essential 4.3.1-fast | 3962278 | 14,64 s | 76,67 s | 1382 MiB |
| SVT-AV1 4.3.1 | 3180125 | 11,64 s | 60,48 s | 1071 MiB |

Bei nahezu gleicher Dateigröße (Abweichung <5 %): SSIMULACRA2 PSYEX/Essential/Standard bei dunkler Animation 85,04/83,25/84,54, Außenaufnahme 71,55/73,19/73,65, bewegter Straße 72,53/72,79/74,57. Essential P3 RF29,5 erzielte im dunklen Test 84,40 bei -0,9 % Dateigröße und 1,92-facher Geschwindigkeit vs. PSYEX P4 RF30. Keine Garantie für komplette Filme. Standard-SVT bleibt ein sinnvoller Vergleich.

## Release-Gate
Die CI verlangt erfolgreiche GTK-Programmstarts, CLI-Version, dokumentierte Essential-Version, SIMD-Meldung, vollständige AV1-10-bit-Decodes aus 8- und 10-bit-Eingaben in englischer und deutscher numerischer Locale, gültige Dezimaloption im C-Locale, Ablehnung der beiden alten inkompatiblen Optionen, und einen MKV-Test mit 1920x1022, 25 FPS, VFR-Auswahl, RF30, P4 und AAC-Passthrough. Der Locale-Test setzt die Locale nur im Testprozess wie GTK; kein zusätzlicher Code ist im Release enthalten. Dies sind automatisierte Tests, kein interaktiver GUI- oder Hardwaretest.
