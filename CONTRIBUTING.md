# Mitwirken

Kleine Patches, ein Problem pro Änderung. Quellpins und SHA-256 gemeinsam pflegen. Neue Defaults oder Compilerflags nur mit belastbaren Messwerten.

## Vorprüfung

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

Build-/Encoder-Änderungen erst nach [Runtime-Preflight](BUILD.md#lokale-vorprüfung) oder erfolgreicher Beta auf `main`. Testdaten synthetisch oder freigegeben; Logs bereinigen. Beiträge unter GPL-2.0-only.
