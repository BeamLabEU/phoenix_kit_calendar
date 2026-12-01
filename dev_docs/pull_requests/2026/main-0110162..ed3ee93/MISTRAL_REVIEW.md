# Review of the recent main changes (direct pushes `0110162`..`ed3ee93`, 2026-10-25..2026-11-26)

Not a PR: these commits landed directly on `main` between PR #9 and PR #10.
Reviewed as one range, oldest first.

- **Reviewer:** Mistral Vibe
- **Date:** 2026-12-01
- **Range:** `0110162` (own migration chain V1), `3b52a8b` (ExpectedSchema
  manifest), `33c099d` (core pin widened, table-existence probing),
  `daf263a`/`b576d96` (0.4.0), `9c6b19d` (core floor 3.5.0), `ed3ee93` (nonce
  CSP). Dependency-only commits (`29be6a3`, `da18f23`, `87f2842`) were checked
  as lockfile moves only; PR #10's lock updates are already reviewed
  (`10-dependency-security-updates/CODEX_REVIEW.md`).

## Verified as correct

- **`0110162` migration chain V1:** every statement idempotent and
  prefix-qualified; constraints guarded on `(pg_constraint, relname, nspname)`;
  `down/1` only rewrites the `pkcal_schema:N` comment and the test pins that no
  emitted statement matches `DROP|TRUNCATE|DELETE`; the marker query
  parameterises the namespace. `migrations_build_alone_test.exs` proves the
  chain builds both tables without core via `ModuleChainCheck`.
- **`3b52a8b` ExpectedSchema:** generated manifest, `objects/1` materialises the
  `__SCHEMA__` token per prefix; `expected_schema_test.exs` builds the chain
  alone in a scratch schema and runs core's `Repair.verify/1` against it.
- **`ed3ee93` nonce CSP:** `Web.CSP.nonce/1` feature-detects
  `PhoenixKitWeb.CSP` (present in the locked core 3.10.0), answers `nil` on an
  older core so HEEx renders no attribute; the search form's inline
  `onsubmit="return false;"` became `phx-submit={%JS{}}`; the lint test scans
  `lib/` and the resolved `phoenix_live_calendar` source + bundle for unstamped
  inline tags and `on*=` handlers.
- **`9c6b19d` floor 3.5.0:** resolved lock is core 3.10.0 (satisfies
  `>= 3.5.0 and < 4.0.0`); every removed feature-detection target exists in
  core 3.10.0 (`TimeZone.identifier?/1`, `effectively_same?/2`,
  `Auth.merge_user_custom_fields/3`, `TestSupport.PostgresPreflight`,
  `TestSupport.ModuleChainCheck`); the pin-conformance test pins the compound
  form. `mix.exs`, README and AGENTS.md all agree on the floor.

## Findings

### BUG - MEDIUM — fake test modules shadowed the real sibling modules (introduced by `33c099d`)

`33c099d` added `phoenix_kit_staff` / `phoenix_kit_locations` / `phoenix_kit_crm`
as test-only deps, so the ModuleRegistry auto-discovers the REAL modules. The
participants and LiveView suites still registered `FakeStaff` / `FakeCrm` /
`FakeLocations` with the same module keys: 25 "Duplicate module_key" warnings
per run, and `get_by_key/1` (`Enum.find`, first wins) vs
`feature_enabled_checks/0` (`Map.put` reduce, last wins) could disagree —
feature gating for `calendar.invite_staff` / `invite_crm` and the locations
picker became registration-order-dependent.

**Fixed:** the fakes are gone; `with_sibling_modules` and the location-picker
test turn the real modules' enable flags on (`PhoenixKitStaff.enable_system/0`,
`PhoenixKitCRM.enable_system/0`, `PhoenixKitLocations.enable_system/0`) inside
the sandbox transaction. The negative test ("kinds rejected while those
modules are unavailable") still passes because the real modules default to
disabled. Test run after the fix: 0 duplicate-key warnings.

### IMPROVEMENT - MEDIUM — raw SQL and schemaless sources ignored the install's schema prefix

The module adopts `PhoenixKit.SchemaPrefix` (PR #3), so its two schemas target
the `--prefix` schema directly — but the participant-visibility fragments, the
sibling-table existence probe added by `33c099d`, and every schemaless
`from(x in "phoenix_kit_…")` source still named bare tables, which on a
`--prefix` install resolve through `search_path` only. Worst case was the new
`to_regclass('phoenix_kit_staff_people')` probe: under a prefix it would read
NULL and silently drop the staff/CRM kinds from live visibility.

**Fixed:** `events.ex` interpolates the compile-env prefix into the fragment
SQL via module attributes (compile-time, so `fragment/1`'s literal-only rule
also keeps it out of reach of runtime input — Ecto 3.15 rejects interpolated
fragment strings); the existence probe passes the qualified names as `$n`
parameters (Postgrex does not treat `?` followed by `)` as a placeholder — a
`?` version failed 72 tests with `syntax error at or near ")"`, caught by the
suite); every schemaless source runs with `prefix: sql_prefix()` on the repo
call. `schema_prefix_conformance_test.exs` gained two source-scan guards: no
bare `FROM/JOIN/… phoenix_kit_…` in raw SQL, and one prefixed repo call per
schemaless source. On `public` installs nothing changes (the whole 172-test
suite passes).

### IMPROVEMENT - LOW — CHANGELOG gap for the 3.5.0 floor (`9c6b19d`)

The floor moved `>= 2.65.0 and < 4.0.0` → `>= 3.5.0 and < 4.0.0` (dropping
cores 2.65–3.4 for consumers) with no changelog entry; the 0.4.0 entry still
documents 2.65.0. **Fixed:** `Unreleased` now records the floor move and the
prefix-qualification change alongside the CSP entry.

### IMPROVEMENT - LOW — stale "no module code loaded" claims (`33c099d`)

The participants suite moduledoc and the AGENTS.md testing bullet claimed the
sibling modules' code is not loaded in the suite; the test-only deps load (and
auto-register) it. **Fixed:** both now say the suite seeds the physical tables
schemaless and never *calls* sibling code (the standalone proof stands), while
the sibling chains build the tables as test-only deps and tests drive the real
enable flags — never register a fake over the auto-discovered module.

### NITPICK — not fixed on purpose

- `participant_kind_dynamics/1` runs one existence probe per listing query
  (an extra roundtrip). Caching it (e.g. in ETS keyed by prefix) would trade
  freshness for speed; a table can appear mid-process when a sibling module is
  enabled. Left as is — correctness over a roundtrip.
- The prefixed-install path is verified by source scans and the shared
  compile-env prefix, not by a prefixed test run: the prefix is compile-time
  (`Application.compile_env(:phoenix_kit, :prefix)`), so a prefixed integration
  test would need a separately compiled build. Core's own
  `prefix_migration_test.exs` is the pattern if that ever becomes worth it.

## Gate

- `mix test`: 172 tests, 0 failures (PostgreSQL available), 0
  duplicate-module warnings (was 25).
- `mix precommit` (compile `--warnings-as-errors` + format + credo --strict +
  dialyzer): see the commit; clean.
