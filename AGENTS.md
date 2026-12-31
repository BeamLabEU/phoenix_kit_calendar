# AGENTS.md

Guidance for AI agents working on `phoenix_kit_calendar`.

## Overview

Personal calendars for PhoenixKit: one implicit calendar per user, with
fine-grained sub-permissions controlling access to *other* people's calendars.
This module is the reference consumer of core's sub-permission system
(`calendar.view_others` / `calendar.edit_others`) — it exists both as a real
feature and as the proving ground for that permission expansion. Events can
carry participants drawn from platform users, staff, and CRM contacts and
companies, plus a linked location; all of that is read schemalessly from the
sibling tables, so no sibling module code is required.

- **Depends on:** `phoenix_kit` `>= 3.15.0 and < 4.0.0` (Hex), `phoenix_live_calendar` `~> 0.5` (hard; the server-rendered month component, `MiniCalendar`, and the hook bundle), `gettext` `~> 1.0` (the module's own backend), `phoenix_live_view` `~> 1.1`.
- **Consumed by:** nothing calls the `Events` API. `phoenix_kit_dashboards` discovers `phoenix_kit_widgets/0` at runtime (duck-typed, one-way; no dependency in either direction).
- **Admin surface:** one tab, `:admin_calendar` at `/admin/calendar` (`Web.CalendarLive`, `live_view:` routing, group `:admin_modules`, priority 645, `match: :prefix`, permission `calendar`).
- **Module key** `"calendar"`; settings prefix `calendar_` (`calendar_enabled`).

## What this module does NOT do

- No recurrence, and no separate calendars table — events are keyed by `owner_uuid` (deliberate v1 simplifications).
- Does not change its tables through core. Core's chain still creates them, but their shape is this module's: `PhoenixKitCalendar.Migrations` (V1 adopts them) is where every change goes (see Database & migrations).
- Never requires sibling module code. Staff, CRM, and location integrations read the physical tables with schemaless queries; an unused module means empty tables mean no-ops. Do not add `phoenix_kit_staff` / `phoenix_kit_crm` / `phoenix_kit_locations` as deps.
- No dependency on `phoenix_kit_dashboards`; the widgets are a duck-typed contract the dashboards Registry discovers.
- Never logs an event title to the activity feed. The feed is readable by any holder of the dashboard/activity permission — broader than calendar permissions — so only uuids go in.
- No per-person participant query behind the people panel's `empty` badge: it counts events a person OWNS in the visible range, so someone with only participated events can still read `empty` (a deliberate NIT).
- Week/day views, drag-to-move/resize, and a `live_render` embed contract are not built (see TODOs).

## Commands

```bash
mix deps.get
createdb phoenix_kit_calendar_test          # once; DB-backed tests are tagged :integration and auto-skip without it
mix test
mix precommit                # compile --warnings-as-errors + format + credo --strict + dialyzer; run before every commit
```

`phoenix_kit*` deps resolve from Hex. To run against a local checkout, export
`<APP>_PATH` (the dep's app name upper-cased plus `_PATH`); `pk_dep/3` in
`mix.exs` swaps the Hex pin for a `path:` dep at resolve time. Unset means the
Hex pin, so `mix hex.publish` is unaffected. Run `mix deps.get` with the var
exported before the first `mix test` (a stale lock aborts on the optional
`igniter` dep), and never commit a hand-edited `path:` tuple.

```bash
PHOENIX_KIT_PATH=../phoenix_kit mix deps.get && PHOENIX_KIT_PATH=../phoenix_kit mix test
PHOENIX_LIVE_CALENDAR_PATH=../phoenix_live_calendar mix test
```

`mix test.setup` / `mix test.reset` are aliases for creating / dropping and
recreating the test database.

Repo-local aliases:

- `mix quality` — `format` + `credo --strict` + `dialyzer` (applies formatting).
- `mix gettext.extract --merge` — refresh `priv/gettext/default.pot` and merge it into every locale after adding or changing a string; `mix gettext.extract --check-up-to-date` is part of `mix precommit`.
- `mix quality.ci` — `format --check-formatted` + `credo --strict` + `dialyzer`: it CHECKS formatting rather than applying it, so run `mix format` first.

## Conventions

- Module key `calendar`; tab id `:admin_calendar`; URL segment `calendar`. Sub-permission keys are dotted: `calendar.view_others`, `calendar.edit_others`, `calendar.invite_platform_users`, `calendar.invite_staff`, `calendar.invite_crm`.
- Paths go through `PhoenixKitCalendar.Paths` (`index/0`, `people/1`) over `PhoenixKit.Utils.Routes.path/1`; never hardcode `/admin/calendar`.
- Routing: the single tab carries `live_view: {Web.CalendarLive, :index}`; there is no `route_module/0`. Never hand-register plugin routes in a host router.
- LiveView macro: `use PhoenixKitWeb, :live_view` (`CalendarLive`, the only LiveView). It renders inside core's admin layout with `<.admin_page_header>`; no `LayoutWrapper`. The three widgets are `Phoenix.LiveComponent`s.
- Gettext: the module owns its backend, `PhoenixKitCalendar.Gettext` (`use Gettext.Backend, otp_app: :phoenix_kit_calendar`), and its catalogues in `priv/gettext/` (`default.pot` + `en`, `et`, `ru`, `uk`, `de`, `fr`, `es`, `it`, `pl`, `zh` — every language core ships, because a module that declares a backend is asked ONLY that backend for its labels and flashes, so a missing language reads English there; `priv` ships in the Hex package). Every module uses `use Gettext, backend: PhoenixKitCalendar.Gettext`; `CalendarLive` re-points the `:live_view` macro's core backend with a second `use Gettext` right after it (`test/phoenix_kit_calendar/gettext_scan_test.exs` pins the order and fails on `backend: PhoenixKitWeb.Gettext` anywhere in `lib/`, and on any HEEx text node or literal `title`/`aria-label`/`placeholder`/`alt` in `lib/**/web` outside `gettext`; `gettext_ast_scan_test.exs` walks the AST of all of `lib/` for string literals in RESULT position (never an argument of another call) — `{"…"}`, `if`/`case`/`cond` branches and `||`/`<>` operands in templates and code, `<%= "…" %>`, `label=`/`*_label=`/`prompt=`/`page_title=`/`sublabel=`/`options=`/`phx-disable-with`/`data-confirm`, `label:`/`sublabel:`/`name:`… values (a lowercase single word counts there), `{"Label", value}` tuples, a `def` returning a capitalised phrase, `assign(:page_title, …)`, `put_flash`, `add_error`, `{:error, "…"}` and a variable bound to a phrase — with a fail-first case per shape; a lowercase identifier or class list is not text). Data that core renders later is a raw msgid, never a translated string: `gettext_noop/1` plus `gettext_backend: PhoenixKitCalendar.Gettext` on the tab and on `permission_metadata/0` (sub-permission labels inherit it); core looks them up at render. The widget catalogue (`phoenix_kit_widgets/0`: names, descriptions, view names, settings labels, category) is `gettext_noop/1` data too — the dashboards registry memoizes it in `:persistent_term` and translates catalogue strings through its own backend only, so these stay English in the dashboard UI until it asks a provider's backend; never call runtime `gettext/1` there. Months, weekdays and the grid's labels come from `Web.Texts` (`calendar_translations/0` is the `translations` map `phoenix_live_calendar` takes; the widgets use the same names for their dates) — build it in the process that renders, never cache it. A short month has two forms: the stand-alone one (`month name, short`, the mini month's header, capitalised in every language) and the one after a day number (`month name in a date, short`, `short_date/1`; ru `16 мая`, `16 мар.`), so a language that differs between them can say so. The mini month draws its own heading (`Texts.month_heading/1`, `pgettext("month and year heading", …)`; zh `2026年12月`) with the lib's header turned off; the full-size grid's title still comes from the lib as `{month} {year}`, which is why zh month names read `5月`. A date and a time join through `Texts.date_time/2`. Changeset messages the form shows (`Schemas.Event`) are worded through the backend when the changeset is built, since core's inputs look an unknown message up only in core's own `errors` domain. `notification_text` of `participant_added` is stored on the activity row at write time but worded in the READER's language (`RecipientLocale.for_rendering/1` of the added user, installed with `in_locale/2`: their saved preference, else the site's content language), since core shows it as stored. Workflow: write the English msgid, `mix gettext.extract --merge`, fill every `msgstr` in every locale but `en` (no fuzzy, no `#~`; reuse core's wording for a term core already has), `mix format`, extract again; `mix precommit` fails on a stale template (`gettext.extract --check-up-to-date`) and `test/phoenix_kit_calendar/gettext_catalogue_test.exs` on an untranslated, fuzzy or obsolete entry, a changed placeholder or a wrong plural-form count. Test locale: `Gettext.put_locale/1` (the process-wide locale module backends read), and for a LiveView mount put the locale in the session (`LiveCase`).
- JS hooks: `js_sources/0` (duck-typed, no `@impl` — core's compiler discovers it) declares `phoenix_live_calendar`'s prebuilt bundle (`static/assets/phoenix_live_calendar.js`, global `PhoenixLiveCalendarHooks`). Progressive enhancement only — the month view is fully server-rendered. Never register a hook from an inline `<script>` (morphdom does not execute inserted script tags, so it vanishes on LiveView navigation). The page also uses core's `PkDialogTrigger` and `PkDialogDraft` hooks. `css_sources/0` is `[:phoenix_kit_calendar, :phoenix_live_calendar]`.
- Content-Security-Policy: what the module renders has to pass a host's nonce policy (`script-src 'self' 'nonce-…'`). An inline `<style>`/`<script>` takes `nonce={CSP.nonce(:style)}` with `alias PhoenixKitWeb.CSP` (core's module, in the floor; it answers `nil` when the host set no nonce, and HEEx then renders no attribute). It reaches the widgets' LiveView process through core's `on_mount PhoenixKitWeb.CSP`. No inline event handlers (`onclick=`, `onsubmit=`): use a `phx-` binding or a `Phoenix.LiveView.JS` command (a form that must not submit takes `phx-submit={%JS{}}`). The module has no JS of its own; `test/phoenix_kit_calendar/web/csp_inline_tags_test.exs` fails on a tag without the nonce or a handler attribute in `lib/`, renders the two widgets' `<style>` with and without a nonce, and scans the resolved `phoenix_live_calendar` source and bundle for the same. Inline `style="…"` attributes (the widgets' `fit_text`) still need `style-src-attr 'unsafe-inline'`.
- `enabled?/0` reads `calendar_enabled`, rescues, catches `:exit`, and returns `false`.
- Authorization lives in the context (`Events`): every function takes the caller's `Scope` and authorizes against the TARGET calendar's owner via `Scope.can?/2` (which also requires the module to be enabled — a stale scope can't act on a disabled module). The LiveView only mirrors these decisions cosmetically. Two invariants hold regardless of the calling UI:
  1. `owner_uuid` is NEVER cast from attrs — creation takes it as an explicit, separately-authorized argument; the schema doesn't cast it; an update can't move an event between calendars.
  2. Mutations are load-then-authorize: `update_event/4` and `delete_event/3` reload by uuid and the event's PERSISTED owner decides the required permission, never the caller's in-memory struct.
- Participant per-kind gating (the three invite subs) is validated in the CONTEXT (`Participants.replace_participants/3`), never only in the UI. `Participants.list_for_event/2` honours the same read boundary as `Events.get_event/2`.
- The create modal's target owner (`name="owner"`) stays OUTSIDE the changeset; `sanitize_owner/2` clamps unknown or unauthorized values to self and the context re-authorizes the explicit argument. Without `edit_others` no owner UI renders and any crafted owner param is sanitized to self.
- The layer selection lives in the URL (`?people=uuid1,uuid2` | `?people=all` | absent = `{me}`); `sanitize_selection/2` runs on every mount/patch, dropping unknown ids and ignoring the param entirely without `view_others`.
- Times: timed events are stored in UTC and shown in the VIEWER's timezone (`TimeZone.for_viewer/1`: `user_timezone` → site `"time_zone"` → `"0"`; an IANA id or a legacy fixed offset, never a number). Every conversion goes through core's per-instant helpers (`parse_datetime_local/2`, `format_datetime_local/2`, `shift_to_offset/2`, `TimeZone.date_start/2` / `local_date/2` / `from_wall/2`). A time that is only shown goes through `Web.WhenText` (core's `Utils.Date.for_viewer/3`: the viewer's zone, the site's `date_format` / `time_format`), never a literal `strftime` pattern; an end on another day than the start carries its date. Never collapse a zone to one number and add it (`offset_to_seconds/1` is deprecated in core). All-day events are real dates; the form's end date is INCLUSIVE ("last day") and converted to the exclusive storage form at the params boundary (`shift_inclusive_end/1` / `inclusive_end_display/1`). See `dev_docs/guides/timezones.md`.
- The modal opens INSTANTLY (users need feedback after a click): `<.modal keep_in_dom>` + `PkDialogTrigger` on the grid + `JS.dispatch("pk:dialog-show")` on the New event button; the body is a skeleton until `@show_event_modal`, and the `get_event` error path pushes `pk:dialog-close` so a client-opened dialog can't hang empty.
- `color` is a whitelist of daisyUI `bg-*` semantics plus four static Tailwind hues (`Schemas.Event.colors/0`); `@static_text_colors` in the LiveView pairs explicit text colors for the static ones. Never accept arbitrary CSS classes. Owner palette classes (`owner_color/1`) are complete static strings for Tailwind purge safety.
- Activity logging: `Events.tap_log/4` on every committed mutation (`calendar_event.created` / `updated` / `deleted`, `module: "calendar"`, `mode: "manual"`) through core's `PhoenixKit.Activity.log/3`, which never raises; `opts[:actor_uuid]` overrides the scope's user. Metadata carries only `owner_uuid` (PII rule above). Logging is isolated from the PubSub broadcast so a logging failure never suppresses the live update. `Participants` logs `calendar_event.participant_added` with `target_uuid` for newly added entries only (that is what core fans out as a notification).
- Live updates: each committed mutation broadcasts `{:calendar_event_changed, owner_uuid}` on `Events.pubsub_topic/0` via `PhoenixKit.Config.pubsub_server/0` (no-op when the host configures none). Minimal payload — owner uuid only, no record, no PII.
- Widgets query through the authorized context path with the widget's `scope` assign — a shared dashboard never leaks anyone else's events — and render defensively (nil scope/settings/size → empty state, never a crash) via `Web.WidgetSupport`, every helper of which answers in the VIEWER's frame.
- Soft-delete: none of its own; participant resolution and the search sources exclude rows with `status = 'trashed'` in the staff/CRM/locations tables.
- Schema prefix: raw SQL and schemaless `from(x in "phoenix_kit_…")` sources cannot inherit `PhoenixKit.SchemaPrefix`, so they carry `Application.compile_env(:phoenix_kit, :prefix)` themselves: fragments interpolate a compile-time `@qualifier` (`"prefix."`, or `""` when unset), `to_regclass` gets the qualified name as a `$n` parameter, and every schemaless repo call takes `prefix: sql_prefix()`. Unset stays `nil`/unqualified, exactly like the schemas — never default it to `"public"`. `test/schema_prefix_conformance_test.exs` scans for all three.
- The `:phoenix_kit` requirement keeps the compound `>= 3.15.0 and < 4.0.0` form (a three-segment `~> 3.15.x` excludes every later core minor and breaks `mix deps.get` for consumers); the floor is the core the current release is built and tested against (3.15.0, also the first with `Utils.Date.for_viewer/3` and `Migrations.ModuleChain`; 3.10.0 was the first with `PhoenixKitWeb.CSP` and `TimeZone.for_viewer/1` / `date_start/2` / `local_date/2`, which are called directly). A core feature above the floor is feature-detected (`Code.ensure_loaded?/1` first, see Landmines). `test/core_pin_conformance_test.exs` pins this and fails if a `path:` dep is committed.

### Landmines

- Timezone tests with numeric offsets (`"3"`) pass while every DST bug is live → tests MUST use IANA values and a window in the opposite season from "now" (or a north+south pair); see the guide.
- A new `test/support/*.ex` module is compiled but not loaded at test-helper time (Elixir 1.19 loads only `:test_load_filters` matches) → add it to the `Code.require_file/2` list in `test/test_helper.exs`, in dependency order.
- No `postgres` role on the local Postgres → `psql -lqt` finds the DB, the Repo connect fails, and every `:integration` test silently skips behind a "Could not connect" warning that reads as a pool timeout (`connection not available … dropped from queue`), not an auth error → export `PGUSER` (and `PGPASSWORD` if needed).
- Comparing two timezones by their offset "now" flips at the next DST switch with neither value changed → compare IANA ids by rule (`TimeZone.effectively_same?/2`) and anything involving a legacy offset by the fortnightly year signature (`tz_differs?/2`).
- `function_exported?/3` alone answers `false` for a core module that has merely not been loaded (the normal state under a release) → feature-detect with `Code.ensure_loaded?/1` first.

## Architecture

```
lib/phoenix_kit_calendar.ex             PhoenixKit.Module impl: module_key/0, enabled?/0, permission_metadata/0,
                                        admin_tabs/0, css_sources/0, js_sources/0, phoenix_kit_widgets/0
lib/phoenix_kit_calendar/
  gettext.ex                            the module's Gettext backend (catalogues in priv/gettext/)
  events.ex                             Events context: can_view?/2, can_edit?/2, list_events/5, list_all_events/4,
                                        get_event/2, readable?/2, participant?/2, count_events_by_owner/4,
                                        create/update/delete, live location names, activity log + broadcast
  migrations.ex                         own migration chain (V1 adopts the two core-created tables)
  participants.ex                       list_for_event/2, replace_participants/3 (diff in one transaction)
  sources.ex                            schemaless search facade: users / staff / CRM contacts / CRM companies /
                                        locations; browse mode, per-source cap, cross-source dedup
  paths.ex                              Paths.index/0, Paths.people/1
  schemas/event.ex                      Event (time-shape validation, color/status whitelists)
  schemas/participant.ex                Participant (kind/target shape, unique constraints)
  web/calendar_live.ex                  the admin page: layers panel, event modal, tz frame, pickers
  web/texts.ex                          month / weekday names, grid labels, short dates in the viewer's language
  web/when_text.ex                      an event's times and dates as the viewer reads them (zone, site formats)
  web/widget_support.ex                 viewer-scoped, fail-soft helpers shared by the widgets
  web/upcoming_widget.ex                calendar.upcoming
  web/today_agenda_widget.ex            calendar.today
  web/mini_month_widget.ex              calendar.mini_month
```

### Permission model

| Key | Grants |
|-----|--------|
| `calendar` | The admin page + full control of YOUR OWN calendar |
| `calendar.view_others` | Read-only access to other users' calendars |
| `calendar.edit_others` | Create/edit/delete on other users' calendars (implies view) |
| `calendar.invite_platform_users` | Add platform users as participants |
| `calendar.invite_staff` | Add staff people as participants (staff module must be enabled) |
| `calendar.invite_crm` | Add CRM contacts and companies as participants (CRM module must be enabled) |

- Sub-keys are declared in `permission_metadata/0` (`sub_permissions:`) and stored as dotted keys in core's `phoenix_kit_role_permissions`. Core enforces sub-implies-base (granting a sub auto-grants `calendar`; revoking `calendar` cascades the subs off).
- Role recipes: **Employee** = `calendar`; **Junior Manager** = + `view_others`; **Boss** = + `edit_others`. Admin/Owner hold everything by default (Owner always; Admin via auto-grant, Owner-revocable).
- Page access needs the base key (core's admin `on_mount` chain). Everything finer is decided per event by the context.

### Data model

Tables (core's chain), UUIDv7 PKs, `use PhoenixKit.SchemaPrefix` on both schemas:

- `phoenix_kit_calendar_events` — `owner_uuid` FK → users (`ON DELETE CASCADE`: a personal calendar follows its account), `title`, `description`, `location` (name snapshot), `location_uuid`, `all_day`, `starts_at`/`ends_at` (`utc_datetime`, timed), `starts_on`/`ends_on` (`date`, all-day), `color`, `status` (`active`/`cancelled`). Ends are EXCLUSIVE (`[start, end)`, iCal-style, matching `phoenix_live_calendar`). CHECK `calendar_event_time_shape` enforces exactly one pair per row matching `all_day` with end > start; the changeset nils the inactive pair when `all_day` flips so form toggling can't trip it. CHECK `calendar_event_status`. Indexes on `(owner_uuid, starts_at)` and `(owner_uuid, starts_on)`.
- `phoenix_kit_calendar_event_participants` — `event_uuid` FK → events (CASCADE), `kind` (`user` / `staff_person` / `crm_contact` / `crm_company` / `free_text`), `target_uuid` (NULL only for `free_text`), `display_name` (the only snapshot), `added_by_uuid`. CHECKs `calendar_participant_kind`, `calendar_participant_shape`; unique `idx_calendar_participants_target` (event, kind, target) and `idx_calendar_participants_free_text` (event, `LOWER(display_name)`).
- A person's schedule = events they OWN plus events they currently RESOLVE as participating in (one EXISTS fragment over the physical staff/CRM/membership tables). See `dev_docs/guides/participants.md`.

### Runtime contracts

| Contract | Shape |
|----------|-------|
| PubSub topic | `Events.pubsub_topic/0` = `"phoenix_kit_calendar:events"`, payload `{:calendar_event_changed, owner_uuid}` |
| Calendar component messages | `{:calendar_date_click, date}`, `{:calendar_event_click, id}`, `{:calendar_range_change, %{start:, end:}}` |
| Setting | `calendar_enabled` (boolean) |
| Activity actions | `calendar_event.created` / `.updated` / `.deleted` / `.participant_added`; `resource_type: "calendar_event"` |
| URL state | `?people=uuid,uuid` or `?people=all`; absent = own calendar |
| External sources (`phoenix_kit_calendar_sources/0`) | Another module's read-only items on a person's OWN calendar: `[%{key, label, module_key, items: {mod, fun}}]`, `fun.(user_uuid, from, until)` → `%{items, truncated}` (`ExternalSources` moduledoc has the item shape). Asked for the window on every load, never copied; the SOURCE decides what the user may see. Grid id `"ext:<source>:<id>"` (never an event uuid), opened read-only with the item's `url`. Hidden per person on `custom_fields["calendar_hidden_sources"]`. Not on the widgets yet |
| Widgets (`phoenix_kit_widgets/0`) | `calendar.upcoming` (`limit`, `show_location`; 60-day horizon), `calendar.today` (`show_location`; all-day first then by time), `calendar.mini_month` (a dot on each day with events); all `module_key: "calendar"`, sizes in the dashboards lattice |

## Database & migrations

Owns a versioned chain: `PhoenixKitCalendar.Migrations` via
`migration_module/0`, marker `pkcal_schema:<N>` as a `COMMENT ON TABLE` on
`phoenix_kit_calendar_events` (none reads as 0), currently **V1**. The marker,
the prefix check and the constraint guards go through core's
`PhoenixKit.Migrations.ModuleChain`: a catalog that cannot be read RAISES
(`ModuleChain.UnreadableError`), never answers 0, since 0 makes
`mix phoenix_kit.update` write a V1 migration. The SQL is data
(`up_statements/2`, `down_statements/2`); `up/1` / `down/1` `execute/1` it,
so they only work inside an `Ecto.Migration` run. `mix phoenix_kit.update` runs
core's chain, then a generated wrapper calling `up(prefix:, version:)`.

- **V1 adopts the two tables core's chain creates**
  (`phoenix_kit_calendar_events`, `phoenix_kit_calendar_event_participants`,
  from core's V141), exactly as a fresh core install builds them, with core's
  names. On existing installs only the marker is new; where core no longer
  creates the tables, the same statements create them.
- **A change to these tables is a new version here, never a core migration** —
  core refuses one since V223 (its `PhoenixKit.Migrations.ModuleOwnedTables`;
  plan: core's `dev_docs/plans/2026-10-25-module-table-ownership.md`). Until
  core's `ExpectedSchema` hands the tables over, a version that reshapes an
  object the manifest declares must take it out of the manifest first, or
  `mix phoenix_kit.repair` restores the old shape; one that only adds objects the
  manifest never names needs no core step.
- **Never edit a shipped version's statements**: append behind `target >= N` in
  `up_statements/2` and bump `@current_version`. **`down/1` never drops a
  table** (`migrations_test.exs` asserts no emitted statement matches
  `DROP|TRUNCATE|DELETE`).
- **Proof the chain stands alone:** `test/phoenix_kit_calendar/migrations_build_alone_test.exs`
  runs core's `PhoenixKit.TestSupport.ModuleChainCheck`.
  `test/phoenix_kit_calendar/migrations_test.exs` pins every table, index and
  constraint name, each FK's delete action and prefix threading, and checks the
  statements against core's manifest.

UUIDv7 PKs; `use PhoenixKit.SchemaPrefix` on both table-backed schemas
(`test/schema_prefix_conformance_test.exs` enforces it).

## Testing

- Test DB `phoenix_kit_calendar_test` (`MIX_TEST_PARTITION` suffix honoured); `PGUSER` / `PGPASSWORD` / `PGHOST` honoured, defaulting to `postgres` / `postgres` / `localhost`.
- Without Postgres: the behaviour test, the two conformance tests, and the changeset tests run; everything on `DataCase` / `LiveCase` is `@moduletag :integration` and is excluded. `test_helper.exs` probes for the DB with `psql -lqt`, then connects; either failure prints a warning and excludes `:integration`.
- Schema: `PhoenixKit.Migration.ensure_current(PhoenixKitCalendar.Test.Repo, log: false)` builds core's full chain (which still creates the calendar tables), then `PhoenixKitCalendar.Migrations.up_statements/1` is replayed when the marker is behind. `test_helper.exs` also starts `PhoenixKit.PubSub.Manager`, `PhoenixKit.ModuleRegistry`, and `PhoenixKit.Users.RateLimiter.Backend` (`Auth.register_user/2` hits it), forces core's URL prefix to `/`, and starts the test Endpoint only when the DB is available.
- Support modules (`test/support/`): `DataCase` (sandbox owner, `errors_on/1`), `LiveCase` (`fake_scope/1`, `put_test_scope/2`, imports `Phoenix.LiveViewTest`), `Test.Endpoint` (`server: false`), `Test.Router` (`/en/admin/calendar` in a `live_session` with `Test.Hooks` `:assign_scope`, which mirrors the session's `"phoenix_kit_test_scope"` onto `:phoenix_kit_current_scope` / `:phoenix_kit_current_user`), `Test.Layouts`, `Test.Repo`, `ActivityLogAssertions` (`assert_activity_logged/2`, imported into both cases).
- `fake_scope/1` builds a real `%Scope{}` with a real `%User{}`, a precise `cached_permissions` MapSet, and an optional `user_timezone`. Events tests still create REAL users (`Auth.register_user/2`) because `owner_uuid` is a genuine FK.
- The participants suite seeds the physical staff/CRM/locations tables schemaless with `Repo.insert_all/2` and never calls sibling module code — that is the standalone proof; keep it that way. The sibling modules are test-only deps (`only: :test`): their chains build those tables in `test_helper.exs`, and a test that needs a source offered turns the REAL module's enable flag on (`PhoenixKitStaff.enable_system/0` etc.) — never register a fake module over the auto-discovered one, it shadows `ModuleRegistry.get_by_key/1` and logs a duplicate-key warning.
- The widget suite pins that a shared dashboard never leaks another viewer's events.
- Timezone tests use IANA zones across both hemispheres and windows in the opposite season (Landmines).
- Known noise: `mix test` prints "redefining module PhoenixKitCalendar.Test.*" warnings — `test_helper.exs` `Code.require_file`s the support modules that `elixirc_paths(:test)` already compiled. Harmless.

## Feature notes

| Feature | Constraint that must hold | Guide |
|---------|---------------------------|-------|
| Timezones | Storage is UTC; every conversion is per-instant through core's helpers in the viewer's frame; the modal's input frame converts with the frame the values were DISPLAYED in before recomputing it; zone identity is compared by rule or year signature, never by today's offset. | `dev_docs/guides/timezones.md` |
| Calendar layers and the event modal | The visible set is URL state sanitized on every mount/patch; the modal opens client-side instantly and authorizes per event against the persisted owner; the owner picker is outside the changeset and clamped to self; a reconnect restores the draft only after re-fetching and re-authorizing. | `dev_docs/guides/calendar-layers.md` |
| Participants and locations | Sibling tables are read schemalessly, never through sibling code; visibility resolves LIVE (company = current members); per-kind invite gating is enforced in the context; only newly added entries notify; the location name is snapshotted at save and re-resolved live at read. | `dev_docs/guides/participants.md` |

## Versioning & releases

SemVer. The version is single-sourced in `mix.exs` (`@version`); `version/0`
reads it at compile time and the behaviour test asserts against
`Mix.Project.config()[:version]`, so nothing else needs bumping.

Release procedure (the steps the maintainer runs):

1. Bump `@version` in `mix.exs`; add a `CHANGELOG.md` entry headed `## x.y.z - YYYY-MM-DD`.
2. `mix precommit` clean.
3. Commit (`"Bump version to x.y.z"`) and push; verify the push landed.
4. `mix hex.publish`.
5. Tag, matching the form of the newest existing tag (`git tag --sort=-creatordate | head -1` shows it), and push the tag.
6. GitHub release via `gh release create` if the repo does those (`gh release list` shows whether it does).

Tags are immutable pointers: never tag before the commit is pushed and the
publish has succeeded.

## Pull requests & commits

- Commit messages start with an action verb (`Add`, `Update`, `Fix`, `Remove`, `Merge`).
- Version bumps and CHANGELOG entries land with the release commit on upstream, not in feature PRs.
- Reviews and other notes go into `dev_docs/`, by the rules in "dev_docs" below. Review severities: `BUG - CRITICAL/HIGH/MEDIUM`, `IMPROVEMENT - HIGH/MEDIUM`, `NITPICK`.

## dev_docs

Same layout as core (core's `AGENTS.md` "dev_docs" and `dev_docs/README.md`).
Make a folder when its first file is written.

| What you are writing | Where it goes |
|---|---|
| A review of one pull request | `dev_docs/pull_requests/{year}/{pr_number}-{slug}/{AGENT}_REVIEW.md` |
| A release review (everything since the last release, before the next) | `dev_docs/release_reviews/{version}/{AGENT}_REVIEW.md` |
| Any other review (direct commits, a batch of merges, a topic, a week) | `dev_docs/reviews/{YYYY-MM-DD}-{topic}/{AGENT}_REVIEW.md` |
| A handoff, or a bug report or spec sent by a host or a module | `dev_docs/handoffs/{YYYY-MM-DD}-{topic}.md` |
| The design of a change | `dev_docs/plans/{YYYY-MM-DD}-{topic}.md` |
| The diagnosis of one bug | `dev_docs/investigations/{YYYY-MM-DD}-{topic}.md` |
| A pattern checked across the codebase | `dev_docs/audits/{YYYY-MM-DD}-{topic}-audit.md` |
| How a part of this module works, for contributors | `dev_docs/guides/{topic}.md` (no date here, unlike core: this file links to them by name) |

- **`pull_requests/` holds pull requests only**, and only it has a `{year}/` level. Every folder in it starts with a real PR number. A review of several PRs at once writes one file per PR there and its summary in `reviews/`.
- **A release review is filed under the version it is for** (`release_reviews/0.6.0/`), never under a date or a commit range. Every agent reviewing that release uses the same folder.
- **Each agent writes its own file** (`CLAUDE_REVIEW.md`, `CODEX_REVIEW.md`, `MISTRAL_REVIEW.md`, …) and never edits another agent's. A second review of the same thing by the same agent is a new section in its own file, or a file with the date in its name (`CODEX_REVIEW_2026-11-21.md`).
- **A review is written to its file, not only said in the chat.** A review that fixed things names the commits. In a PR folder, `FOLLOW_UP.md` records how each finding was resolved.
- **Moving a document:** `git mv` it, then fix the links to it (`git grep` the old path).
- `dev_docs/` is never published: it is not in `package/0`'s `files`.

## TODOs

- Week/day views (the lib supports them; month is the polished one).
- Recurrence.
- `live_render` embed contract (the LV body is componentizable; the widgets cover dashboards today).
- Translate the widget catalogue in the dashboards UI (needs `phoenix_kit_dashboards`: its `Widget` should carry `gettext_backend` / `gettext_domain`, as `Slot` does, to look a provider's strings up in the provider's backend).
- Drag-to-move/resize via the lib's hooks (`enable_hooks` + `on_event_drop`/`on_event_resize`).
- A permission-scoped activity feed would be the right home for event titles; until core offers one, titles stay out of the global feed.
