> Historischer Stand vor der Umstellung auf Essential. Aktuelle Dokumentation: [ESSENTIAL.md](ESSENTIAL.md) und [README.md](README.md).

# Lohnt sich ein Ubuntu-Fork?

**Ja, als separat gepflegte PSYEX-Variante für Ubuntu.** Ein Neustart des alten Workflows reicht für einen Build auf seiner bisherigen Basis. Für eine aktuelle HandBrake-Oberfläche braucht es eine Portierung. Ein kleines Repository mit festgelegten Quellständen hält den Pflegeaufwand überschaubar. Ein dauerhafter Fork des kompletten HandBrake-Quellbaums wäre dafür unnötig.

## Was tatsächlich eingestellt wurde

Am 24.12.2026 lieferte die [GitHub-API für die Workflows](https://api.github.com/repos/kentooo/HandBrake-SVT-AV1-PSYEX/actions/workflows) bei allen fünf Plattformen den Status disabled_inactivity. Die 20 Ubuntu-Läufe unter den zuletzt abgerufenen 100 plattformübergreifenden Läufen waren erfolgreich. Der [letzte sichtbare Ubuntu-Lauf](https://github.com/kentooo/HandBrake-SVT-AV1-PSYEX/actions/runs/30807401826) datiert vom 03.08.2026. Das [Ubuntu-Prerelease](https://github.com/kentooo/HandBrake-SVT-AV1-PSYEX/releases/tag/ubuntu_psyex_build) listete beide Programme und eine Prüfsummendatei. Die alten Programme wurden nicht ausgeführt.

Beim [Ursprungsprojekt](https://github.com/njooobe/HandBrake-SVT-AV1-PSY/actions/workflows/nightly-ubuntu.yml) schlugen dagegen die 20 Ubuntu-Läufe in der entsprechenden Stichprobe fehl. Daraus lässt sich keine Fehlerursache für kentooos Build ableiten.

Der geprüfte [Workflow](https://github.com/kentooo/HandBrake-SVT-AV1-PSYEX/blob/3910cb000aa9c230d5348251f2760dba394b7898/.github/workflows/nightly-ubuntu.yml) holt den Branch preview eines zweiten Forks. Der Dateiname enthält trotzdem master. Das alte Patchskript löscht bei --clone den Ordner HandBrake und kann lokale Änderungen mit einchecken. Der Release-Job entfernt den vorherigen Download, bevor die neue Veröffentlichung gesichert ist. Der neue Ablauf vermeidet alle drei Eingriffe.

## Patchprüfung

Alle sechs alten Patches ließen sich einzeln auf [kentooo/HandBrake 1ca4809](https://github.com/kentooo/HandBrake/tree/1ca4809c558516d39f0dfc074744662e585b5e53) anwenden. Auf dem offiziellen HandBrake 1.12.0, Commit d565485, ergab sich folgendes Bild.

| Alter Patch | Befund und Entscheidung |
| --- | --- |
| 0001 Presets | Passt. Die negativen PSYEX-Presets −2 und −3 bleiben verfügbar. 11 bis 13 werden intern auf 10 abgebildet. |
| 0002 Name | Passt mit Zeilenversatz. Eindeutige Anzeige als PSYEX. Interne IDs svt_av1 und svt_av1_10bit bleiben erhalten. |
| 0003 Encoderquelle | Scheitert. HandBrake verwendet inzwischen SVT-AV1 4.3.1. Direkter Bezug von PSYEX 59d1a025 mit geprüfter Prüfsumme. Der entpackte Quellbaum stimmt mit kentooos PSYEX-Archiv überein. |
| 0004 Windows ARM | Äußerer Patch passt, für Ubuntu amd64 entbehrlich. Die beiden internen HandBrake-Patches A01 und A02 für SVT 4.3.1 scheitern separat an PSYEX. Der betreffende PD0-Code aus A02 existiert dort in dieser Form nicht. Beide werden ausschließlich beim gebundenen PSYEX-Stand ausgelassen. |
| 0005 Flatpak | Passt, betrifft ein ausgeschlossenes Ausgabeformat. |
| 0006 Kapitel | Scheitert. HandBrake setzt den Bildtyp inzwischen vor jedem Bild zurück. Die reguläre Behandlung von Kapiteln bleibt erhalten. Der Test mit zwei Kapitelanfängen ergab zwei Schlüsselbilder. |

Die ursprüngliche Tune-Liste war irreführend. PSYEX verwendet 3 für Subjective SSIM und 4 für Still Picture. Standard-SVT verwendet die Namen iq und ms-ssim. Die VMAF-Einstellung 5 lehnt PSYEX ab. Die Portierung benennt die verfügbaren Modi korrekt und weist inkompatible, bis zum Encoder durchgereichte Tune-Namen zurück. Bei alten Presets kann bereits die Oberfläche unbekannte Einträge verwerfen. Nach dem Import die Auswahl kontrollieren.

## Pull Requests

Bei [kentooo](https://github.com/kentooo/HandBrake-SVT-AV1-PSYEX/pulls?q=is%3Apr) ergab die Abfrage über alle Zustände keine eigenen Pull Requests. Geprüft wurden die Beschreibungen und Dateilisten von 14 PRs im Ursprungsprojekt und 13 PRs bei PSYEX. Die für die Portierung entscheidenden Änderungen wurden mit dem Quellcode abgeglichen.

| Änderung | Bewertung |
| --- | --- |
| [njooobe #28](https://github.com/njooobe/HandBrake-SVT-AV1-PSY/pull/28) | Die feste Vorgabe eines Zehn-Sekunden-Intervalls entfiel bereits im aktuellen HandBrake. Ohne keyint entscheidet der Encoder. Explizites keyint=250 funktionierte. |
| [njooobe #24](https://github.com/njooobe/HandBrake-SVT-AV1-PSY/pull/24) und [PSYEX #21](https://github.com/BlueSwordM/svt-av1-psyex/pull/21) | Der vorgeschlagene Schutz gegen ungültige UV-Modi bei spy-rd ist im geprüften Encoder vorhanden. Kein doppelter Patch. |
| [njooobe #17](https://github.com/njooobe/HandBrake-SVT-AV1-PSY/pull/17) | Windows-spezifische Vorgeschichte. Das Abschalten von cpuinfo ließ PSYEX hier nur C-Code auswählen. Mit separat geprüftem cpuinfo-Archiv wurde SIMD erkannt. |
| [njooobe #25](https://github.com/njooobe/HandBrake-SVT-AV1-PSY/pull/25) | Anstelle eines dauerhaft gespeicherten Cargo-Caches verwendet der Build cargo-c 0.10.28 mit SHA-256. Die Konfiguration prüft libdovi explizit. |
| [njooobe #4](https://github.com/njooobe/HandBrake-SVT-AV1-PSY/pull/4), #6, #12, #15, #18 | PR-Tests übernommen. Werkzeuge und Pakete an Ubuntu 24.04 angepasst. LTO bleibt für den ersten Build aus. |
| njooobe #3, #7, #19, #21, #27 | Windows-, Flatpak- und macOS-Änderungen sind hier entbehrlich. |
| [PSYEX #16](https://github.com/BlueSwordM/svt-av1-psyex/pull/16), #22–27 | Änderungen an Quantisierung, Viertelschritten, Filtern und hbd-mds sind im gewählten Stand bereits enthalten. |
| [PSYEX #30](https://github.com/BlueSwordM/svt-av1-psyex/pull/30) | Offen. Ändert Source/App/CMakeLists.txt für die eigenständige Encoder-App. HandBrake baut nur die Bibliothek. Kein Nachweis für funktionierendes Dolby-Vision-Passthrough. |
| PSYEX #18, #20, #34, #35 | macOS oder Anzeige und Hilfetexte der eigenständigen App. |

## Eigene Prüfungen und Grenzen

Die lokale Testumgebung war Debian 13 mit GCC 14.2, ausgewählten Ubuntu-24.04-Werkzeugen und Headern. Geprüft wurden die HandBrake-Quellen, FFmpeg 9.1 mit den HandBrake-Patches, oneVPL 2.17.0, PSYEX 3.0.2-B und cpuinfo e649baaa. Prüfsummen und Patchanwendung auf dem originalen Release-Archiv waren erfolgreich. HandBrakes Make-Ziel svt-av1.install baute und installierte die statische Bibliothek. Die geänderten C-Dateien common.c und encsvtav1.c wurden kompiliert. ShellCheck und actionlint fanden in der abschließenden Prüfung keine Fehler.

Ein isolierter Test rief die echten HandBrake-Funktionen für Initialisierung, Kodierung und Abschluss auf. Er verwendete deren Optionsparser, Kapitelverwaltung und die gebaute PSYEX-Bibliothek. Testhilfen ersetzten die übrige Anwendung, darunter das Speichern von Container-Metadaten. Das Ergebnis wurde als roher AV1-Bitstrom durch FFmpeg dekodiert. Testbild 480 × 272, 24 Bilder/s, zwei Sekunden, Preset 4, RF 30, Tune 0, AQ 2.

| Test | Ergebnis |
| --- | --- |
| 8 Bit | 48 von 48 Bildern dekodiert, yuv420p |
| 10 Bit | 48 von 48 Bildern dekodiert, yuv420p10le |
| Kapitel bei 0 und 1 Sekunde | In beiden Durchläufen Schlüsselbilder bei 0 und 90.000 Zeitbasiseinheiten |
| Fehlerbehandlung | Vier abgelehnte Einzeloptionen und drei inkompatible Tune-Namen führten kontrolliert zum Abbruch der Initialisierung. |
| CPU-Erkennung | SIMD im Test aktiv. Der konkrete Befehlssatz hängt vom Prozessor ab. |

Die früheren Optionen enable-prdo=1, sharpness-level=1, restoration-filtering=1 und spy-rd=0.5 wurden einzeln vom PSYEX-Parser abgelehnt. Die ersten drei wurden entfernt beziehungsweise durch sharpness=1 und enable-restoration=1 ersetzt. spy-rd=1 ist ein eigener Testwert. Die gültigen ganzzahligen Stufen sind 0, 1 und 2. Der Test mit aq-mode=1 meldete einen experimentellen Modus und deaktivierte Variance Boost. Bei aq-mode=2 blieb der Boost aktiv.

## Ubuntu-Build vom 24.12.2026

[GitHub Actions, Lauf 1](https://github.com/MrSepp/HandBrake-PSYEX-Ubuntu/actions/runs/51660245320) für [f26cb89](https://github.com/MrSepp/HandBrake-PSYEX-Ubuntu/commit/f26cb89960832d439dfdb6be18b566831bfb8698) war erfolgreich. Beide Programme wurden unter Ubuntu 24.04 für x86-64 kompiliert und gelinkt. Der GTK-Hilfsaufruf unter Xvfb und die Versionsabfrage der CLI gelangen. Das Protokoll bestätigt aktiviertes QSV und libdovi sowie PSYEX 3.0.2-B mit SIMD. HandBrakeCLI erzeugte zwei MKV-Dateien mit AV1 in 8 und 10 Bit. FFmpeg dekodierte alle 48 Bilder pro Datei fehlerfrei. Die Meldung zu spy-rd=0.5 stammt aus dem absichtlichen Negativtest.

Das heruntergeladene Archiv enthielt ausschließlich ghb und HandBrakeCLI. Beide Dateien waren ausführbar (0755). Die SHA-256-Werte beider Programme stimmten mit dem Build-Protokoll überein. Das ZIP entsprach der von GitHub gemeldeten Prüfsumme.

| Datei aus Lauf 1 | SHA-256 |
| --- | --- |
| ZIP von GitHub | `fba72c2f5415098f3a867fa6c8d0a82acf723d092c99b594750fa09f2363dfa8` |
| TAR.GZ | `5ecf3239ac8fcd6026786e5ee6d38e6bc627e5c825d9c3e5551e6947f7196cfa` |
| ghb | `1a883e4a354e044188a579d8cc708e80b05641c356b5d07c1a8514306a0f21ba` |
| HandBrakeCLI | `d3552a2ca4ef5818a8211d69b53ec8c631f25ba98d0b3be3a6f8cbda828dc901` |

**Noch offen** sind ein interaktiver Test der GTK-Oberfläche, Hardwarebeschleunigung auf dem Zielgerät, Audio- und HDR-Passthrough sowie ein Langzeittest mit realem Material. Ein Vorteil bei Qualität, Geschwindigkeit oder Dateigröße gegenüber SVT-AV1 4.3.1 ist bislang nicht belegt.
