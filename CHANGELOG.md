## 0.7.0 - 2027-01-01

No migration.

### Changed

- **Requires `phoenix_kit >= 3.15.0 and < 4.0.0`** (was `>= 3.13.0`). Update core together with this release (`mix deps.update phoenix_kit`); a host on an older core stays on the previous version.
- **Event times follow the site's date and time formats** and the viewer's time zone.

### Fixed

- **An event that ends on another day shows its end date** in the event window. Only the end time was shown, for external items too.
- **`mix phoenix_kit.update` no longer takes an unreadable database for a missing installation.** The migration version is read through core's `ModuleChain`, which raises when it cannot read it. A failed read used to count as "not installed", which could produce a migration whose rollback drops the module's tables.

## 0.6.0 - 2026-12-21

### Changed

- **Core floor raised to `>= 3.13.0 and < 4.0.0`.** This release is built and tested against core 3.13.0. Hosts on an older core stay on 0.5.0. Run `mix deps.update phoenix_kit` if your lock holds an older core, and read core's 3.11–3.13 upgrade notes (3.13.0 needs `mix phoenix_kit.update` for V240/V241 and Ueberauth 0.12). No migration of this module's tables.
- **`phoenix_live_calendar` floor raised to `~> 0.5`** (it was `~> 0.2`), the line the module is tested on. 0.4.0 changed the calendar's sizing to container queries, so older versions gave a layout this module never tested. Run `mix deps.update phoenix_live_calendar` if your lock holds an older one.
- New runtime dependency: `gettext ~> 1.0` (the module's own backend). The Hex package now ships `priv/` (the catalogues).

### Added

- **The calendar is translated.** The module has its own Gettext backend, `PhoenixKitCalendar.Gettext`, with catalogues for every language core ships: `en`, `et`, `ru`, `uk`, `de`, `fr`, `es`, `it`, `pl`, `zh`. What it covers:
  - the admin page, the event modal, the people panel, the pickers, the flashes and the form's validation messages;
  - the admin tab label and the permission matrix entries (`calendar` and its five sub-permissions). Core looks these up in the module's backend when it renders them;
  - month and weekday names, and the labels of the month grid (passed to `phoenix_live_calendar` as its `translations` map);
  - the dates in the three dashboard widgets. A short date follows the language's order and month form (`Dec 16`, `16 дек.`). The mini month draws its own heading (`2026年12月` in `zh`).
- The "added to an event" notification is written in the language of the person who was added: their saved preference, else the site's content language. Before, it used the language of whoever added them.

### Not yet translated

- The names, descriptions and settings labels of the widgets in the dashboards' "add widget" catalogue stay English. `phoenix_kit_dashboards` translates catalogue strings through its own backend only. They are marked for translation here, so they translate once dashboards asks a provider's backend.
- The full-size month grid's title still comes from `phoenix_live_calendar` as `{month} {year}`.

## 0.5.0 - 2026-12-05

### Changed

- **Core floor raised to `>= 3.10.0 and < 4.0.0`.** Hosts on an older core stay on 0.4.0. The calendar now calls core directly wherever it used to check whether a function existed or keep its own copy:
  - `PhoenixKitWeb.CSP` for the nonce;
  - `TimeZone.for_viewer/1` for the viewer's zone;
  - `TimeZone.date_start/2` for the bounds of the month window;
  - `TimeZone.local_date/2` for "today";
  - `TimeZone.from_wall/2` for the zone comparison;
  - `TimeZone.identifier?/1` / `effectively_same?/2` and `Auth.merge_user_custom_fields/3`.

  No migration.
- **The module works under a nonce Content-Security-Policy** (`script-src 'self' 'nonce-…'`, no `'unsafe-inline'`). The `<style>` of the "Upcoming events" and "Today's agenda" dashboard widgets carries the host's nonce (`PhoenixKitWeb.CSP.nonce(:style)`). The host sets the nonce up through core (`config :phoenix_kit, csp_nonce_assign_key: …`, see core's `PhoenixKitWeb.CSP`). Without one, no attribute is rendered. The people search form no longer has an inline `onsubmit="return false;"`. An empty `phx-submit` JS command takes the submit instead, so pressing Enter in the field still does nothing and the search still runs as you type. No migration.
- A dashboard widget with no signed-in viewer now uses the site's `time_zone` setting, not `"0"`. That is the same rule as the calendar page.
- Test-only: the participant and LiveView suites turn on the real staff, CRM and locations modules (test-only deps) instead of registering fake modules with the same keys. The test helper calls core's Postgres preflight and module-chain check directly.

### Fixed

- **Installs with a schema prefix** (`config :phoenix_kit, prefix:`). These read the same schema as the module's Ecto schemas now, not whichever one `search_path` finds:
  - the participant-visibility SQL;
  - the check for the staff and CRM tables;
  - the participant and location searches.

  With no prefix configured, these queries stay unqualified and resolve through `search_path`, as the schemas do. No migration.
- A colleague's stored timezone that is an empty string now reads as the site default (core's rule), not as UTC, when you enter times in their zone.

## 0.4.0 - 2026-10-27

### Changed

- **Core pin widened to `>= 2.65.0 and < 4.0.0`:** works with core 3.x (core 3.0 stops creating the module tables; this module's own chain builds its tables). The floor is the first core with the `file_references/0` and `expected_schema/0` callbacks, which now carry `@impl PhoenixKit.Module`.

- Tests build the tables the participant sources read but do not own (staff people, locations, CRM contacts and companies) by running those modules' chains, which are now test-only dependencies (`phoenix_kit_staff`, `phoenix_kit_locations`, `phoenix_kit_crm`). Hosts without them are unaffected. The external-items LiveView test uses its own source key, since the real CRM source is now discovered too. The transitional "core's ExpectedSchema manifest" test is removed.

### Added

- **The module supplies the manifest of its 2 tables** (`expected_schema/0`, `PhoenixKitCalendar.ExpectedSchema`), so `mix phoenix_kit.repair` and `mix phoenix_kit.doctor` check and repair them again, now from the module's own chain instead of core's manifest. Generated from `PhoenixKitCalendar.Migrations` by core's `dev_docs/squash/generate_module_manifest.exs`, never edited by hand. Core uses it from the first release after 2.64.1; before that nothing reads it. Repair is additive (it creates what is missing and reports the rest) and checks the tables only while the database is at the chain's current version. No migration.
- The module's own migration chain, `PhoenixKitCalendar.Migrations`
  (`migration_module/0`). V1 adopts the two calendar tables core's chain
  creates (core's V141), exactly as a fresh core install builds them, and stamps
  a `pkcal_schema:1` marker. Nothing changes on an existing install but the
  marker; from now on a change to these tables ships here instead of in core. A
  test proves the chain builds the tables without core (core's
  `PhoenixKit.TestSupport.ModuleChainCheck`).

## 0.3.0 - 2026-10-24

### Added

- **External sources: other modules' items on a person's calendar** (PR #9).
  A module may export `phoenix_kit_calendar_sources/0` (or be listed under
  `config :phoenix_kit_calendar, source_providers: [...]`) naming a function
  that returns, for a user and a time window, the items that are theirs (a CRM
  meeting they are a party to, say). The calendar asks on every load and
  copies nothing, so a moved or cancelled item is right on the next look. The
  source decides what the user may see; `PhoenixKitCalendar.ExternalSources`
  documents the contract and the item shape.
  - Items appear on the viewer's own calendar only, never a colleague's, in
    one colour, struck through when cancelled.
  - A switch per source in the page header shows or hides it; the choice is
    stored on the user's custom fields (`"calendar_hidden_sources"`,
    `ExternalSources.hidden/1`, `set_hidden/3,4`).
  - An item opens read-only in the event dialog: when, where, which source,
    and a link to where it is managed. All-day items show their dates, not a
    midnight clock time.
  - A source that raises, times out or returns malformed items (including a
    wrongly typed optional field) contributes nothing; the person's own events
    still show. At most 300 items are drawn per window.
  - Not on the dashboard widgets yet.

### Changed

- Dependencies refreshed to `phoenix_kit` 2.64.1 and `phoenix_live_calendar`
  0.5.1. The `phoenix_kit` requirement is unchanged (`>= 2.38.0 and < 3.0.0`).

## 0.2.3 - 2026-09-26

### Changed

- **Requires `phoenix_kit >= 2.38.0 and < 3.0.0`.** Activity entries go through
  core's `PhoenixKit.Activity.log/3`, which never raises, and the acting user is
  read with `PhoenixKitWeb.Actor` — both first shipped in core 2.38.0, so they
  are called directly rather than feature-detected. Logged rows are unchanged.

### Fixed

- **A scope carrying a plain-map user is read the same everywhere.**
  `Scope.user_uuid/1` only matches a `%User{}` struct, so such a scope logged
  no actor, and the calendar page and dashboard widgets saw no viewer — no own
  calendar, empty widgets — while the context still authorized the user. Every
  actor and viewer read now goes through `PhoenixKitWeb.Actor.uuid/1`.
- Adding participants no longer crashes the page when resolving who to notify
  times out on the database after the save has committed; the notification is
  skipped and the participants stay saved.

## 0.2.2 - 2026-09-07

### Fixed

- **Timezones now resolve at each question's own instant, not today's.** Since
  core 2.13.9 a stored timezone is an IANA id (`Europe/Warsaw`), not a number,
  and this module was still turning it into one offset and adding that. Every
  conversion goes through core's per-instant helpers instead, so a named zone
  follows daylight saving on the date being shown:

  - The day window (`Events.list_events/5`, `list_all_events/4`,
    `count_events_by_owner/4`) resolved both bounds with the zone's offset
    *today*. A Tallinn viewer opening January from September got both bounds an
    hour early — the last local hour of January 31 fell out of the month and
    the last hour of December 31 leaked in. Each bound is now read at its own
    date.
  - The calendar page took `today` from UTC. Between local and UTC midnight
    (00:00–03:00 in Tallinn in summer) the grid highlighted yesterday, "New
    event" prefilled yesterday, and on the first of a month the page opened on
    the previous month.
  - The cross-timezone indicator compared offsets, which could not read an IANA
    id at all: `Europe/Warsaw` and `America/New_York` compared equal, so the
    "Use their timezone" checkbox never appeared. Two ids are now compared by
    their daylight-saving rule, and anything involving a legacy offset by a
    year-round signature — so the answer can't flip at the next switch with
    neither value changed.
  - That indicator's labels were a numeric parse of the value and read "Alice
    is in UTC — you are in UTC" for any two named zones. They are core's own
    labels now.

- **The dashboard widgets order events in the viewer's timezone.** The sort key
  compared an all-day event's local start DATE against a timed event's UTC
  instant. For any viewer east of UTC an early-morning event outranked the same
  day's all-day events — 02:00 in Tallinn is 23:00Z the day before — so Today
  listed it above the all-day rows it leads with, and Upcoming placed it under
  the previous day. `WidgetSupport.sort_key/2` now takes the viewer's timezone;
  the sets of events shown were never affected, only their order.

- Replaced daisyUI 4 classes on the event modal that style nothing in v5.

### Changed

- Dependency updates, most notably `phoenix_kit` 2.2.0 → 2.15.1 (which brings
  the IANA timezone database via `tz`), plus `phoenix` 1.8.13,
  `phoenix_live_view` 1.2.11, `oban` 2.24.1, `ecto` 3.14.2 and the transitive
  set around them.

  The `:phoenix_kit` requirement stays `~> 2.0`. The timezone work is
  feature-detected, so this release still resolves and runs against a core
  below 2.13.9 — it simply has no IANA identifiers to tell apart there.

## 0.2.1 - 2026-08-11

### Changed

- Dependency updates: `phoenix_kit` 2.2.0 and the transitive set it pulls
  (`phoenix` 1.8.10, `hackney` 4.7.3). No source changes in this package.

## 0.2.0 - 2026-08-10

### Changed

- **⚠️ Requires `phoenix_kit ~> 2.0`.** The core pin moved to `~> 2.0`, so this
  release no longer resolves against core 1.7.

  Core 2.0.0 squashes the migration chain into a single `V135` baseline and makes
  V135 the chain's floor: `mix ecto.migrate` now *refuses* on a database below it
  rather than migrating. Check `mix phoenix_kit.status` **before** upgrading. A
  host below V135 must install `phoenix_kit 1.7.236` — the migration bridge, the
  last release carrying the full pre-squash chain — migrate until the reported
  version is at least V135, and only then move to 2.0.

  This package does not call migration internals, so the change is the pin
  itself.

## 0.1.0 - 2026-07-11

Initial release. Personal calendars for PhoenixKit — one implicit calendar per
user, with fine-grained sub-permissions (`calendar.view_others` /
`calendar.edit_others`) controlling access to *other* people's calendars.

### Added
- **`Web.CalendarLive`** (`/admin/calendar`) — month view via
  `phoenix_live_calendar`'s `CalendarComponent`, create/edit/delete modals,
  a "Calendars" panel for switching or overlaying other users' calendars
  (permission-gated), and live cross-tab updates via a scoped PubSub topic.
- **`Events` context** — the authorization boundary for all calendar reads
  and mutations. Every function authorizes against the target calendar's
  owner via `Scope.can?/2`; mutations are load-then-authorize against the
  persisted owner, and `owner_uuid` is never cast from user-supplied attrs.
- **Timed and all-day events** (`starts_at`/`ends_at` vs `starts_on`/`ends_on`,
  exclusive end, iCal-style), stored in true UTC and displayed/entered in the
  viewer's offset-hours timezone, with a cross-timezone indicator + explicit
  "Use their timezone" entry mode when editing another owner's calendar.
- **Participants** — invite platform users, staff, or CRM contacts to an
  event via a cross-source search picker with load-more pagination,
  cross-source de-duplication (linked user > staff > CRM contact), and
  source-level invite permission gating.
- **Three dashboard widgets** (`calendar.upcoming`, `calendar.today`,
  `calendar.mini_month`) via the duck-typed `phoenix_kit_widgets/0` contract,
  each scoped strictly to the viewer's own calendar and rendering
  defensively (nil scope/settings/size never crashes the host dashboard).
- Activity logging on every mutation (`calendar_event.created/updated/deleted`).

### Fixed
- Dashboard widgets (`Upcoming`, `Today`) sorted events by default term
  order on a `DateTime` struct instead of chronologically, which silently
  broke "soonest first" / "all-day first" whenever the event set crossed a
  month boundary. Both now sort with an explicit `DateTime` comparator.
- `CalendarLive.mount/3` ran an ungated database query for the people panel
  that never refreshed for the life of the socket (a stale roster after
  mount) and duplicated on the disconnected+connected mount pair. The load
  now happens in `handle_params/3`, in line with the rest of the LiveView's
  fresh-scope-on-every-navigation convention.
- `Events.tap_log/4` ran activity logging and the PubSub live-update
  broadcast in the same rescue block, so a logging failure could silently
  suppress the broadcast too. The two are now isolated from each other.
