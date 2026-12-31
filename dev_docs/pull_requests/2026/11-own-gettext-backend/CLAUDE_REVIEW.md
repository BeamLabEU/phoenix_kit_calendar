# PR #11 — Translate the calendar: own Gettext backend, six languages

- **Author:** Tymofii Shapovalov (`timujinne`)
- **State at review:** OPEN, head `93a08e9` (three commits, the last two answer the author's own review rounds), mergeable into `main` at `5db47d3`
- **Reviewer:** Claude
- **Date:** 2026-12-16

## Scope

The module gets its own backend, `PhoenixKitCalendar.Gettext`, and ten
catalogues (`en`, `et`, `ru`, `uk`, `de`, `fr`, `es`, `it`, `pl`, `zh`; 179
msgids). Every `use Gettext` in `lib/` points at it; `CalendarLive` re-points
the `:live_view` macro's core backend with a second `use Gettext`. Newly
wrapped: the admin tab, permission labels, the widget catalogue (raw msgids),
month and weekday names (`Web.Texts`, handed to `phoenix_live_calendar` as
`translations`), widget dates, changeset messages, and the participant
notification, which is now worded in the added person's language. Four new
test files (catalogue, two source scans, i18n units, a render suite).

Reviewed as the PR head merged with `main` (`5db47d3`, which moved the lock to
core 3.12.0 after the PR branched).

## Verified

- **The second `use Gettext` wins.** gettext 1.1 stores the backend with
  `Module.put_attribute(:__gettext_backend__, …)` at expansion and the macros
  read it per call, so the later statement decides. The template's references
  agree: all 179 entries come from this module's files, none from core.
- **The locale reaches the module's backend.** Core's
  `put_gettext_locale/2` installs the process-global locale (base code) for
  every kit view (`PhoenixKit*`), which covers `CalendarLive` and the
  dashboards LiveView the widgets render in. Nothing translated runs in a
  spawned task, and the language switcher is `href`/`navigate`, so the
  translations assigned in `mount/3` are rebuilt on a language change.
- **Everything called exists at the 3.10.0 floor** (read at the `v3.10.0` tag
  of core): `Tab.gettext_backend`, `permission_metadata`'s `gettext_backend`
  (`ModuleRegistry.permission_gettext/0`, sub-keys inherit it),
  `RecipientLocale.for_rendering/1` and `in_locale/2` (which installs the
  global locale too, so the module's backend follows it), `Auth.get_user/1`,
  and `search_picker`'s `no_matches_label`.
- **`phoenix_live_calendar` at its `~> 0.2` floor** has `MiniCalendar`'s
  `show_header` and `translations` (checked in the 0.2.0 package), so the
  widget's own heading never doubles the lib's.
- **The notification contract.** Core's `Notifications.Render` asks a module
  for `notification_text` "already in the reader's language"; the PR does
  that, and its test adds a `ru` reader while the adder is on `de`.
- **Core ships exactly these ten locales**, and
  `Permissions.localized_module_label/1` asks only the declared backend, so
  shipping all ten is what keeps the matrix label translated everywhere.
- **Catalogues.** Read `ru` and `et` in full, the sentences and the month,
  weekday and date patterns in the other seven. A lint over all nine
  (trailing punctuation, ellipsis style, whitespace, dash, untranslated
  entries) found only true cognates (`Status`, `Orange`, …).
- `mix test` (311) and `mix precommit` pass on the PR merged with `main`.

## Findings

No bugs. Two nitpicks fixed, three points recorded.

### NITPICK — the timezone notice turned change tracking off

`{tz_notice(assigns)}` handed the whole `assigns` to a helper. LiveView
cannot tell which assigns such an expression reads, so it re-evaluates and
re-sends the sentence on every render while the modal is open. The code it
replaced named its assigns in the template.

**Fix prepared:** `tz_notice/4` takes the owner's name, the two zone labels
and the frame flag; the template passes `@people`, `@own_uuid`, … itself.

### NITPICK — the notice the PR rewrote had no test

The PR split the "their timezone / your timezone" sentence into two whole
sentences, and no test rendered either one (before or after the PR).

**Fix prepared:** a render test per locale (`en`, `ru`) with an owner in
`America/New_York` and a viewer in `Europe/Tallinn`: the viewer-frame sentence
on open, the owner-frame sentence after the toggle, and never both.

### NITPICK — AGENTS.md lists neither new file

The Architecture tree lacked `gettext.ex` and `web/texts.ex`, and "Depends
on" lacked `gettext`. **Fix prepared:** both added.

### IMPROVEMENT - MEDIUM — the AST scan can flag strings nobody reads (not fixed)

`gettext_ast_scan_test.exs` treats as user-facing text any variable bound to
a phrase, any `def` returning a capitalised word, any `{:error, "…"}` and any
`{"text", _}` tuple. An SQL string in a variable, a header tuple or
`def schema, do: "Events"` would fail the suite. `lib/` has none today and
`@allow` is the way out, so it is left as is: narrowing the scan now would
trade a real guard for a risk that has not happened. If it fires on a
non-UI string, scope the assignment rule to variables later passed to
`put_flash` / `add_error` instead of growing `@allow`.

### NITPICK — one user read per notified participant (not fixed)

`notification_text/1` calls `Auth.get_user/1` for each newly added user to
find their language, next to the `Sources.resolve_user/1` query that is
already there. It runs after the commit, under `notify_added/3`'s rescue, for
a handful of people at a time; batching it is not worth the code.

### NITPICK — the PR description is stale in three places

It says both plurals use `ngettext` (only "Viewing %{count} calendars" does;
the "refine your search" line went back to `gettext`), counts 181 msgids
(179), and its title says six languages (ten ship). Code and AGENTS.md are
right.

## Not checked

- A build on core 3.10.0 itself: the floor was checked by reading the tag,
  the suite ran on the locked 3.12.0.
- A browser. The grid's `aria-label` and the full-size title still come from
  the lib as `{month} {year}`, which is why `zh` month names read `5月`.
- Native-speaker proofreading of `es`, `it`, `pl`, `zh` beyond a read for
  meaning.

## Where the fixes are

The PR is not merged, so nothing above is on `main`. The three fixes are one
commit on top of the PR head merged with `main` (local branch
`pr-11-review`, `8b7b390`); it lands with the merge or goes to the author's
branch, as the maintainer decides. The catalogue references are re-extracted
in that commit, since the edit moved lines.

## Validation

On `pr-11-review` (PR head + `main` + the fix commit): `mix format`,
`mix test` (313 tests with the database, 0 failures), `mix precommit` clean
(compile --warnings-as-errors, `gettext.extract --check-up-to-date`,
credo --strict, dialyzer: 9 warnings, all the `Gettext.Backend` opaque-type
entry in `.dialyzer_ignore.exs`).

## Second review, 2026-12-31, on core 3.15.0

### IMPROVEMENT - MEDIUM — the widgets' times ignored the site's time format

The PR put the widgets' dates in the viewer's language but left the time a
literal `%H:%M`, so a site on the 12-hour clock read `14:30`. **Fixed:** the
Upcoming and Today widgets take the time from `Web.WhenText.time/2` (core's
`Utils.Date.for_viewer/3`, AM/PM translated). Test added.

### Checked, left as it is

- **`Web.Texts` and core's new month and weekday names**
  (`Utils.Date.month_name/2`, `weekday_name/2`). Core has no short month in its
  in-date form (ru `16 дек.`), no narrow weekdays and no stand-alone short form
  with a capital, which the grid and the widgets need. Taking only some names
  from core would put two catalogues in one calendar.
- **`notification_text` stored in one language.** Core 3.15.0 lets a
  notification type name a `render` function that words the text per reader when
  it is shown. This module declares no notification type; adding one also adds a
  line to everyone's notification settings, which is a product decision. The
  stored text is still in the reader's language as of the moment it is written.
