# Release review for 0.6.0 (Mistral review)

**Range:** `0.5.0..abae0d9` · **Reviewed:** 2026-12-21

Second review, written independently of `CLAUDE_REVIEW.md`. Every claim in that
review was checked against the code rather than trusted. The areas the first
review flagged as less-checked (translations, core changelog, Hex package,
`phoenix_live_calendar` floor) were read in full here.

## What was done

| Area | What I did |
|------|-----------|
| Code diff | Read the full `git diff 0.5.0..abae0d9 -- lib/` and `mix.exs` |
| Translations | Read all 10 `.po` files + `default.pot`, entry by entry |
| Core changelog | Read 3.10.0, 3.11.0, 3.12.0, 3.13.0 entries in full (not keyword search) |
| Hex package | Ran `mix hex.build --unpack`, listed the contents |
| `phoenix_live_calendar` | Downloaded the 0.2.0 tarball, compared attributes and i18n map format against 0.5.1 |
| Tests | `mix test` (313 tests, 0 failures, DB connected), `mix precommit` (clean) |
| Browser | Not done — no browser in this environment |

## Verification of the first review's claims

All claims in `CLAUDE_REVIEW.md` that I could check independently held:

1. **Raw msgids where core renders later.** Confirmed: `module_name/0`,
   `permission_metadata/0`, `admin_tabs/0`, and `phoenix_kit_widgets/0` all use
   `gettext_noop/1`. The tab and `permission_metadata` carry
   `gettext_backend: PhoenixKitCalendar.Gettext`.
2. **Backend re-pointed in `CalendarLive`.** Confirmed: the second `use Gettext`
   comes after `use PhoenixKitWeb, :live_view` (lib/phoenix_kit_calendar/web/calendar_live.ex:54-57).
3. **`notification_text/1` in the reader's language.** Confirmed: uses
   `RecipientLocale.for_rendering/1` + `in_locale/2`, inside the `notify_added/3`
   rescue/catch. `Auth.get_user/1` exists in core 3.13.0 (auth.ex:308).
4. **Changeset messages through the module backend.** Confirmed in
   `schemas/event.ex` and `schemas/participant.ex`.
5. **Packaging.** Confirmed: `package.files` includes `priv`. `mix hex.build
   --unpack` shows all 10 locales + `default.pot` in `priv/gettext/`.
6. **Dialyzer.** Confirmed: 9 skipped, 0 unnecessary, all from the single
   `.dialyzer_ignore.exs` entry (Gettext.Backend opaque `Expo.PluralForms`).
7. **Core floor raise.** Confirmed: `mix.exs` has `>= 3.13.0 and < 4.0.0`,
   `mix.lock` has 3.13.0, `test/core_pin_conformance_test.exs` updated.
   `RecipientLocale.for_rendering/1`, `in_locale/2`, `Auth.get_user/1`, and
   `gettext_backend` on `Tab` all exist in the locked core 3.13.0.

## Core 3.10–3.13 changelog (read in full)

I read all four entries end to end. None of the breaking or removed APIs in
3.11–3.13 are used by this module:

- 3.11.0 removed `Auth.settings_landing_path/1` and `<.aws_region_select>`;
  changed `Auth.set_organization/3`, `remove_from_organization/2`,
  `change_account_type/3`, `Invitations.create_invitation/4` to take `actor:`.
  **None of these are called in `lib/`.** (grep confirms.)
- 3.12.0 changed session expiry to idle-based (V239) — transparent to modules.
  Added `Core.DatetimeInput`, module notification channels, action
  confirmations — none required by the calendar.
- 3.13.0 added the optional `sign_in_methods/0` module callback (the calendar
  doesn't implement it; it's optional), `Tab.matches_route?/2`, V240/V241
  migrations, Ueberauth 0.12. None affect the calendar's code.

The floor raise to 3.13.0 is a policy decision (the core the release was built
and tested against), not driven by a specific API need. That is a reasonable
choice and the CHANGELOG explains it.

## Translations (read entry by entry)

The catalogue test checks completeness, placeholders, and plural-form counts.
It does not check wording. I read every `msgstr` in all 10 locales.

**What's correct:**

- All plural forms match each language's CLDR plural rules (ru/uk/pl have 3
  forms, fr uses `n>1`, zh has 1, etc.).
- All narrow weekday forms match CLDR for each locale (de: M/D/M/D/F/S/S;
  ru: П/В/С/Ч/П/С/В; zh: 一/二/三/四/五/六/日; etc.).
- Month name forms are correctly split between stand-alone (capitalised) and
  after-a-day-number (lowercase where the language requires it): ru `Май` vs
  `мая`, fr `Déc.` vs `déc.`, pl `Gru` vs `gru`.
- Date formats follow each language's order: de `16. Dez.`, fr `16 déc.`,
  zh `12月16日`, et `16. dets`.
- The zh month-and-year heading `%{year}年%{month}` produces `2026年12月`.
- The zh date-and-time separator is a space, not a comma.

**Findings (all NITPICK level):**

| # | Locale | Finding |
|---|--------|---------|
| 1 | de | Systematic space before the ellipsis character in ~7 entries: `"Teilnehmer hinzufügen …"`, `"Personen suchen …"`, `"Wird geladen …"`, `"Wird gespeichert …"`, `"Wird gelöscht …"`, `"Wird hinzugefügt …"`, `"Wird gesucht …"`. German typography sets `…` without a preceding space. |
| 2 | de | Stand-alone short month names carry periods (`Jan.`, `Feb.`, `Apr.`, `Aug.`, `Sept.`, `Okt.`, `Nov.`, `Dez.`). CLDR German stand-alone abbreviated forms have no periods. The mini-month header would read `Jan. 2026` instead of `Jan 2026`. The in-a-date forms correctly have periods. |
| 3 | es, it | `Compact` and `Detailed` are translated as feminine (`Compacta`/`Detallada`, `Compatta`/`Dettagliata`). These are view names in the widget catalogue with no noun to agree with; masculine (`Compacto`/`Detallado`) would be the default. |
| 4 | pl | Inconsistent gender: `Active`→`Aktywne` and `Cancelled`→`Odwołane` are neuter (agreeing with `wydarzenie`), but `Compact`→`Kompaktowy` and `Detailed`→`Szczegółowy` are masculine. |
| 5 | ru | `free-text participants take no target` → `у участника-текста не бывает привязки`. The imperfective `не бывает` ("never happens to have") is indirect; `не имеет` or `не должно быть` would be more direct for a validation message. |

None of these are bugs. They are wording polish that a native speaker would
catch. Findings 1 and 2 (German) are systematic and the most visible.

## Hex package

`mix hex.build --unpack -o /tmp/pkcal-0.6.0` succeeds. The unpacked package
contains `priv/gettext/` with `default.pot` and all 10 locale directories
(`de`, `en`, `es`, `et`, `fr`, `it`, `pl`, `ru`, `uk`, `zh`), each with
`LC_MESSAGES/default.po`. The `priv` entry in `package.files` is correct and
sufficient.

## `phoenix_live_calendar ~> 0.2`

`~> 0.2` admits `>= 0.2.0 and < 1.0.0` — so 0.2.0 through 0.9.x. The lock has
0.5.1; the tests only run on 0.5.1.

I downloaded the 0.2.0 tarball and compared against the locked 0.5.1:

- **Attributes the module passes all exist in 0.2.0.** `CalendarComponent`
  accepts `events`, `views`, `translations`, `date`, `today`, `on_date_select`,
  `on_event_click`, `on_date_range_change`. `MiniCalendar.mini_calendar`
  accepts `show_header`, `translations`, `date`, `today`, `events_by_date`,
  `class`. `DateHelpers.visible_range/3` exists.
- **The translations map format is identical** between 0.2.0 and 0.5.1
  (`day_names`, `day_names_short`, `day_names_narrow`, `month_names`,
  `month_names_short`, `labels`).
- **Two label keys are 0.5.x additions:** `layers` and `ongoing` are not in
  0.2.0's `@default_labels`. On 0.2.0 they are silently ignored — the lib
  falls back to its own defaults for any key it does know. No crash.
- **The real risk is CSS/layout, not API.** The first review notes 0.4.0
  changed sizing to container queries. A host on 0.2 or 0.3 gets a different
  visual layout that this repo never tests. The module's own CSS
  (`:phoenix_kit_calendar` in `css_sources/0`) may also interact differently
  with the lib's older class names.

**Opinion on raising the floor:** Raising to `~> 0.5` before this release is
the safer choice. The module now depends on the `translations` map for its
core feature (translated month grid), and the label keys it provides
(`layers`, `ongoing`) only exist in 0.5.x. On 0.2–0.4 the calendar works but
the layout is untested and two label keys are ignored. The cost of raising is
that hosts on 0.2–0.4 must upgrade the lib — but they would get a better-tested
combination. If the floor stays at `~> 0.2`, the CHANGELOG should note that
0.5+ is recommended. This is a policy call, not a bug.

## Validation

| Check | Result |
|-------|--------|
| `mix test` (DB connected via env PGUSER/PGPASSWORD) | 313 tests, 0 failures, none excluded |
| `mix precommit` | Clean: compile `--warnings-as-errors`, `gettext.extract --check-up-to-date`, `deps.unlock --check-unused`, `hex.audit`, `format --check-formatted`, `credo --strict` (0 issues), dialyzer (passed, 9 skipped per ignore file, 0 unnecessary) |
| `mix hex.build --unpack` | Success; `priv/gettext/` has all 10 locales + `default.pot` |
| Core API usage vs 3.11–3.13 changelog | No removed/changed core API is used in `lib/` |
| `phoenix_live_calendar` 0.2.0 tarball | All used attributes and the i18n map format exist in 0.2.0 |

Not done:

- Browser check of the translated page or widgets (no browser here).
- Native-speaker proofreading (my translation findings above are from reading
  the files, not from a native speaker).

## Findings summary

| # | Severity | Finding | Action |
|---|----------|---------|--------|
| 1 | NITPICK | de: space before `…` in ~7 entries | Fix before or after publish; cosmetic |
| 2 | NITPICK | de: stand-alone short month names have periods where CLDR has none | Fix before or after publish; cosmetic |
| 3 | NITPICK | es/it: `Compact`/`Detailed` as feminine view names | Fix before or after publish; cosmetic |
| 4 | NITPICK | pl: inconsistent gender across status/view labels | Fix before or after publish; cosmetic |
| 5 | NITPICK | ru: `не бывает` is indirect for a validation message | Fix before or after publish; cosmetic |
| 6 | IMPROVEMENT - MEDIUM | `phoenix_live_calendar ~> 0.2` admits 0.2–0.4 which are untested and lack the `layers`/`ongoing` label keys | Consider raising to `~> 0.5` before publish, or note the recommendation in the CHANGELOG |

No BUG-level finding. The release is sound to publish. The translation
nitpicks are cosmetic and can be fixed in a patch release. The
`phoenix_live_calendar` floor is the one decision worth making consciously
before publishing.
