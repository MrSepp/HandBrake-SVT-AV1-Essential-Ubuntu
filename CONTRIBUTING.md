# Contributing

Small, reviewable patches against `main` are welcome. Explain the problem, the affected version, what changed and how it was tested. Keep version pins, hashes, patch contents and the changelog in sync. Encoder defaults are not changed on a hunch.

Before submitting:

```sh
for script in prepare.sh build.sh test.sh; do bash -n "$script" || exit; done
python3 tests/release_ref.py
python3 tests/quality.py --self-test
python3 .github/scripts/sync-build-docs.py --self-test
```

See [BUILD.md](BUILD.md) for compile/runtime validation and the release gates. Use synthetic or otherwise lawfully redistributable test data; share minimal, sanitized logs rather than private media or machine paths. Builds and releases are manually dispatched by the maintainer; a documentation or PR change does not dispatch a new binary build.

Contributions to this repository are GPL-2.0-only; retain upstream notices and observe the dependencies' respective licenses. See [COPYING](COPYING) and [SOURCE.md](SOURCE.md).
