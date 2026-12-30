# Mitwirken

Änderungen klein und nachvollziehbar halten. Problem, betroffene Version, Änderung und Testnachweis gehören in einen Pull Request. Encoder-Defaults, Compilerflags und Qualitätsschwellen nur bei belegtem Nutzen ändern. Versions-Pins, Prüfsummen und Patches gemeinsam pflegen.

## Vorprüfung

Im Repository-Stammverzeichnis:

```bash
for script in build.sh prepare.sh test.sh .github/scripts/*.sh; do
    bash -n "$script" || exit
done
python3 tests/quality.py --self-test
python3 tests/release_ref.py
python3 tests/source_bundle.py
python3 tests/fork_about.py
python3 .github/scripts/sync-build-docs.py --self-test
```

Für Änderungen an Encoder, Build oder Laufzeitabhängigkeiten zusätzlich einen Kandidaten kompilieren und die unabhängigen Runtime-Tests nach [BUILD.md](BUILD.md#lokale-vorprüfung) ausführen. Dabei bei Contrib-Updates den C-API-Smoke-Test und die Lockfile-/Quellpaketprüfung, bei Encoderänderungen die SDR-/HDR-Qualitätsberichte prüfen. Hardware- und Performance-Aussagen separat belegen. Erst nach bestandener Prüfung in `main` übernehmen. Keine automatische Veröffentlichung aus Pull Requests oder Pushes.

Benutze synthetische oder nachweislich für den Zweck freigegebene Testdaten. Logs auf das notwendige Minimum reduzieren und personenbezogene Pfade, Zugangsdaten oder private Medien entfernen.

## Lizenz

Beiträge: GPL-2.0-only. Upstream-Hinweise und die Lizenzen eingebundener Komponenten bleiben erhalten; [COPYING](COPYING) · [SOURCE.md](SOURCE.md).
