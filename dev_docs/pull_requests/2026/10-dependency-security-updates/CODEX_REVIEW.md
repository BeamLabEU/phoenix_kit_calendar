# Review of PR #10

Reviewed `85cb6f6` against `main` at `87f2842`. The PR updates four Hex
lock entries. All four entries already match byte for byte on main, including
the checksums and dependency requirements.

| Package | Before the PR | On both branches |
| --- | --- | --- |
| db_connection | 2.10.2 | 2.10.3 |
| mdex | 0.14.8 | 0.15.0 |
| mdex_native | 0.3.3 | 0.3.5 |
| lazy_html | 0.1.15 | 0.1.16 |

No code findings. The calendar has no direct use of MDEx or its removed
`~m` sigil in its library or tests. Keeping main's lockfile resolves the
merge conflict and preserves its other dependency upgrades.

`mix deps.get --check-locked` and `mix precommit` passed. `mix hex.audit`
reported no advisories or retired packages. All 170 tests passed with
PostgreSQL available.
