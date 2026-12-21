# Review of everything since the 0.4.0 release (`0.4.0..e22b18d`)

- **Reviewer:** Claude
- **Date:** 2026-12-05
- **Range:** `da18f23`..`e22b18d`: core floor 3.5.0 (`9c6b19d`), nonce CSP
  (`ed3ee93`), PR #10 and the lock bumps (`16b1567`, `85cb6f6`, `87f2842`,
  `e22b18d`), and the follow-up `0e19df6` (test-module shadowing,
  schema-prefix qualification). The other reviews of this range are
  `dev_docs/reviews/2026-12-01-direct-commits/MISTRAL_REVIEW.md` and
  `dev_docs/pull_requests/2026/10-dependency-security-updates/CODEX_REVIEW.md`. This one re-checks their
  fixes and adds the core 3.10.0 floor the maintainer asked for.

## Verified

- `phx-submit={%JS{}}` on the people search: LiveView takes the submit and
  runs an empty command, so Enter does nothing, as the removed
  `onsubmit="return false;"` did. The LiveView test pins the attribute.
- Core's `PhoenixKitWeb.CSP` stores nonces in the process dictionary. Its
  `on_mount` restores them in a kit LiveView (`use PhoenixKitWeb, :live_view`),
  so the dashboards LiveView that renders the widgets has them after the
  socket connects as well as on the first render.
- The `to_regclass($n)` probe: the comment about Postgrex and `?)` is right,
  and the names go in as parameters, not interpolated.
- The lock bumps change no code the calendar calls: no MDEx use, and
  gettext 1.1 keeps `use Gettext, backend:`. `mix test` and `mix precommit`
  pass on the resolved lock (core 3.10.0, phoenix_live_calendar 0.5.1).

## Findings

### BUG - MEDIUM — the prefix fix defaulted an unset prefix to `"public"`

`0e19df6` qualified the raw SQL and the schemaless sources with
`Application.compile_env(:phoenix_kit, :prefix) || "public"`. The schemas do
something else: `PhoenixKit.SchemaPrefix` compiles `@schema_prefix nil` when
no prefix is set, so their queries resolve through `search_path`. Take an
install whose tables are found through the role's `search_path` and not in
`public`, with no `:prefix` configured (the setup `SchemaPrefix` replaced).
On that install the events still loaded from the right schema, but:

- the participant-visibility fragments named `public.phoenix_kit_…`, which
  does not exist there, so every calendar listing raised;
- the `to_regclass('public.…')` probe read NULL, so staff and CRM visibility
  would have been dropped without any error;
- every participant and location source queried `public` and rescued to `[]`.

So the CHANGELOG line "no change on `public` installs" held only where the
tables really are in `public`.

**Fixed:** an unset prefix stays `nil`. `Events` builds a compile-time
`@qualifier` (`"prefix."`, or `""` when unset) for the fragments and the
probe. `Sources` passes `prefix: nil`, which Ecto treats as no prefix. With
no prefix set, the SQL is the same SQL 0.4.0 ran, before `0e19df6` started
qualifying it. With a prefix set, it is the same as in `0e19df6`.
`schema_prefix_conformance_test.exs` now fails if `lib/` gives the prefix a
`||` default.

### IMPROVEMENT - MEDIUM — raise the core floor to 3.10.0 and drop the code that bridged older cores (asked for)

Core 3.10.0 has `PhoenixKitWeb.CSP`, `TimeZone.for_viewer/1`, `date_start/2`,
`local_date/2` and `from_wall/2`. The calendar was feature-detecting or
reimplementing each of them:

- `PhoenixKitCalendar.Web.CSP` (unreleased; it was added after 0.4.0) only
  wrapped core's nonce behind `function_exported?` + `apply/3`. It is removed.
  The widgets call `PhoenixKitWeb.CSP.nonce(:style)` directly, the way core's
  own templates do. The two unit tests of the wrapper are replaced by tests
  that render both widgets' `<style>`: no attribute without a host nonce, and
  `nonce="…"` with one. These test the template, which the wrapper tests did
  not.
- `Events.local_midnight/2` → `TimeZone.date_start/2`.
- `CalendarLive.viewer_timezone/2` → `TimeZone.for_viewer/1`; the local
  "today" → `TimeZone.local_date/2`; `identifier?/1` → `TimeZone.identifier?/1`.
- `year_signature/1` built an ISO string for each sample and parsed it back.
  It now calls `TimeZone.from_wall/2` on a `NaiveDateTime`.
- `WidgetSupport.viewer_tz/1` → `TimeZone.for_viewer/1`, keeping its
  never-raise rescue. `local_today/1` → `TimeZone.local_date/2`.
- `ExternalSources` no longer checks `Code.ensure_loaded?(ModuleRegistry)`,
  which every core in the range has.
- The AGENTS.md TODO about collapsing these helpers is done and removed.
- Second pass, after the maintainer asked for more of the old-core code to go:
  `CalendarLive.site_timezone/0` dropped its rescue
  (`Settings.get_setting/2` already answers the default when the DB is down),
  `tz_label/1` calls `TimeZone.label/1` instead of its
  `Settings.get_timezone_label/1` delegate, and `dev_docs/guides/timezones.md`
  loses the feature-detection paragraph and the "pending collapse" section.
  The test router's "core 2.62" comments now describe the two URL shapes
  without the version history.

One behaviour changes slightly. A widget with no scope (or a scope without
a user) now uses the site's `time_zone`, not `"0"`. That is the same rule
the page and the rest of core apply, and on an install that never set a
zone it is still `"0"`.

### IMPROVEMENT - LOW — stale install notes in the README

The README pinned `{:phoenix_kit_calendar, "~> 0.2"}` and said the table
"ships as PhoenixKit core migration V141". Since 0.4.0 the module's own chain
builds or adopts the tables. **Fixed** (`~> 0.5`, own chain, floor 3.10.0).

### NITPICK — fixed

- The people list took a colleague's zone as `u.user_timezone || site_tz`,
  so a stored `""` stayed `""`. The modal's input frame then read it as UTC,
  where core's rule (`for_viewer/1`) reads it as the site default. The list and
  the direct owner lookup now share `effective_tz/2`, which treats `""` as
  unset. Core's changeset normalises `""` to nil, so only a row written around
  it is affected.
- The CSP test module changes the global `:csp_nonce_assign_key` env in its
  render tests, so it now runs `async: false`.
- `participants_test.exs`: an unused `scope` binding printed a compiler
  warning on every run. Removed.
- AGENTS.md gained a schema-prefix convention bullet (qualifier,
  `$n`-parameter probe, `prefix: sql_prefix()`, never default to `public`).

### NITPICK — not fixed on purpose

- The prefix is interpolated without quotes (`myschema.table`). Ecto quotes
  it (`"myschema"."table"`), so the two would differ only for a mixed-case
  prefix, and core's own installer does not support one either.
- Every test run prints `Cache settings unavailable … PhoenixKit.Cache.Registry`
  (core 3.10's settings cache is not started in `test_helper.exs`). Starting
  it would keep cached settings across sandboxed tests, and tests that flip
  enable flags rely on reading fresh values. The noise is harmless, so it
  stays.

## Gate

- `mix test`: 173 tests, 0 failures (PostgreSQL available).
- `mix precommit` (compile `--warnings-as-errors`, format, credo --strict,
  dialyzer): clean.
