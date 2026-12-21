# Release review for 0.6.0 (Claude review)

**Range:** `0.5.0..abae0d9` · **Reviewed:** 2026-12-21

This review lets another agent
recheck the release before it is published. Each claim below gives the command
or file that proves it.

## What the release contains

The diff runs from tag `0.5.0` to `abae0d9`
(`git log --oneline 0.5.0..abae0d9`). The commits after it only organize the
review files and update the review rule in AGENTS.md.

| Change | Where it came from |
|--------|--------------------|
| Own Gettext backend and catalogues in 10 languages | PR #11 (`29d4f25`, `7348a39`, `93a08e9`), merged as `dfdd6ea` |
| Review fixes for PR #11 | `8b7b390`, documented in `dev_docs/pull_requests/2026/11-own-gettext-backend/` |
| Lock refresh (core 3.10.0 → 3.13.0, LiveView 1.2.18, Ueberauth 0.12, …) | `5db47d3`, `ddbbb94` ("Lib upgrades") |
| Core floor `>= 3.10.0` → `>= 3.13.0`, version 0.6.0, CHANGELOG entry | `abae0d9` |

The version is 0.6.0, a minor bump. The core floor is narrower than before and
there is a new runtime dependency (`gettext`), so a patch bump would be wrong. No
public function was removed or changed, and the release has no migration.
`PhoenixKitCalendar.Migrations` is still at V1 (`git diff 0.5.0..HEAD -- lib/phoenix_kit_calendar/migrations.ex`
is empty).

## The core floor raise (`abae0d9`)

Files changed:

- `mix.exs`: `pk_dep(:phoenix_kit, ">= 3.13.0 and < 4.0.0")`, with an updated comment.
- `test/core_pin_conformance_test.exs`: must-admit `3.13.0 3.13.1 3.14.0 3.99.9`;
  must-reject now includes `3.10.0` and `3.12.9`; the moduledoc is updated.
- `AGENTS.md` (`CLAUDE.md` is the same file): the Depends-on line and the pin convention.
- `README.md`: the Requires line.

Recheck:

```bash
grep -rn '3\.10' mix.exs README.md AGENTS.md test/core_pin_conformance_test.exs
#  -> only historical mentions ("3.10.0 was the first with PhoenixKitWeb.CSP …")
grep '"phoenix_kit":' mix.lock   # -> 3.13.0, so the suite runs on the floor itself
mix test test/core_pin_conformance_test.exs
```

The floor was not raised because the code needs a 3.11–3.13 API. I checked the
3.10.0 tarball (`~/.hex/packages/hexpm/phoenix_kit-3.10.0.tar`) for everything
the new code calls: `gettext_backend` on `Tab` and in `permission_metadata`,
`RecipientLocale.for_rendering/1` and `in_locale/2`, and `Auth.get_user/1`. All
of them exist in 3.10.0. The raise is a policy decision: the floor is now the
core version the release was built and tested against. The PR #11 review listed
"A build on core 3.10.0 itself" under Not checked; with the new floor that no
longer matters.

Core 3.11–3.13: I found no change that needs a code change here. I read the
3.13.0 changelog entry, searched the 3.10–3.12 entries by keyword (not read in
full), and compared the 3.10.0 and 3.13.0 sources for:

- the module behaviour callbacks (3.13 adds the optional `sign_in_methods/0`);
- `Tab` (`matches_route?/2` added) and `Permissions` (identical);
- the `search_picker` attributes the page passes (`no_matches_label` exists in both);
- `cache/cache.ex` (identical between 3.10.0 and 3.13.0).

## Review of the changes since 0.5.0

I read the whole `lib/` diff
(`git diff 0.5.0..HEAD -- lib`). The `.po` files were checked by the
catalogue test, not by reading them.

Verified, no change needed:

1. **Raw msgids where core renders later.** The tab label, the permission labels
   and descriptions, and the widget catalogue use `gettext_noop/1`, never a
   runtime `gettext/1`. The tab and `permission_metadata` carry
   `gettext_backend: PhoenixKitCalendar.Gettext`.
2. **The backend is re-pointed in `CalendarLive`.** The second `use Gettext`
   comes after `use PhoenixKitWeb, :live_view`, and
   `gettext_scan_test.exs` pins that order.
3. **`notification_text/1`.** It runs only for a target that resolves to a user
   uuid (`Sources.resolve_user/1` plus the `is_binary` guard). `Auth.get_user/1`
   returns `nil` for an invalid uuid, and `for_rendering(nil)` falls back to the
   site default. The whole loop sits inside the `notify_added/3`
   rescue/catch, so a failed lookup never undoes the save.
4. **Changeset messages.** They go through `gettext/1` when the changeset is
   built, so they are in the locale of the process that builds the form.
5. **`Texts`.** It builds the maps per call, never at compile time or in a
   cache. `"+%{count} more"` keeps the literal `%{count}` for the lib to fill
   in. It is a single form, not a plural, because the lib interpolates it.
6. **The `phoenix_live_calendar` attributes used** (`translations`,
   `show_header` on `MiniCalendar`, `DateHelpers.visible_range/3`, and the
   label keys `prev_month`, `go_to_today` and so on) exist in 0.2.0, the
   floor of the `~> 0.2` requirement. I checked the 0.2.0 tarball. On an older
   lib, a label key the lib does not know reads English. Nothing breaks.
7. **Packaging.** `package.files` now includes `priv`, so the catalogues ship.
   `gettext` is in `extra_applications`.
8. **Dialyzer.** The 9 skipped warnings are all the one entry in
   `.dialyzer_ignore.exs` (the `Gettext.Backend` opaque `Expo.PluralForms`).
   `Unnecessary Skips: 0`.

Findings:

| # | Severity | Finding | Action |
|---|----------|---------|--------|
| 1 | NITPICK | The test log prints about 165 `Cache settings unavailable: unknown registry: PhoenixKit.Cache.Registry` warnings. Core's `Cache` write paths (`put`, `invalidate*`) log without the `compilation_or_test_mode?` guard that its read paths have, and `test_helper.exs` does not start `PhoenixKit.Cache.Registry`. The noise is older than this release: core's `cache.ex` is identical in 3.10.0 and 3.13.0. | Not fixed. It is test noise only. Starting core's settings cache in the helper would make settings cached across sandboxed tests, which is a behaviour change to weigh separately. The better fix is the guard in core. |
| 2 | IMPROVEMENT - MEDIUM | `phoenix_live_calendar` is required as `~> 0.2`, but the suite only runs on the locked 0.5.1. 0.4.0 changed sizing to container queries. A host locked to 0.2 or 0.3 gets a different layout that this repo never tests. | Not changed, because it is outside the requested scope. Raising it to `~> 0.5` is a candidate for the next release. AGENTS.md would need the same change. |
| 3 | NITPICK | The widget catalogue strings stay English in the dashboards UI. This is a known limitation, recorded as a TODO in AGENTS.md. | Documented in the CHANGELOG under "Not yet translated". |

No BUG-level finding.

## Validation (on the release commit, before any publish)

| Check | Result |
|-------|--------|
| `mix test` (with the database, `PGUSER` set) | 313 tests, 0 failures, none excluded |
| `mix precommit` | Clean: compile `--warnings-as-errors`, `gettext.extract --check-up-to-date`, `deps.unlock --check-unused`, `hex.audit`, `format --check-formatted`, `credo --strict` (no issues), dialyzer (passed, 9 skipped per the ignore file) |

Not done:

- `mix hex.build`.
- A browser check.
- Native-speaker proofreading of the catalogues.

## Release steps still to run (AGENTS.md "Versioning & releases")

1. ~~Bump `@version`, add the CHANGELOG entry~~: done (`0.6.0`, `## 0.6.0 - 2026-12-21`).
2. ~~`mix precommit` clean~~: done.
3. Push `main` (`abae0d9` and the review-file commits after it) and verify that the push landed.
4. `mix hex.publish --yes`.
5. `git tag 0.6.0` (bare form, matching `0.5.0`) and `git push origin 0.6.0`. Only
   after the publish succeeds.
6. `gh release create 0.6.0`, if `gh release list` shows the repo makes releases.

## How to recheck quickly

```bash
git show --stat abae0d9                    # the release commit's files
git diff 0.5.0..abae0d9 -- lib mix.exs        # code under release
mix test && mix precommit                  # both must be clean
mix hex.build --unpack -o /tmp/pkcal-0.6.0 && ls /tmp/pkcal-0.6.0/priv/gettext   # 10 locales + default.pot
```

## Follow-up to the Mistral review (2026-12-21)

[MISTRAL_REVIEW.md](MISTRAL_REVIEW.md) found no bug. I checked each finding
before acting on it. The fixes are in the commit that adds this section, so the
release is no longer just `abae0d9`: it also has a new `phoenix_live_calendar`
requirement and one Russian string.

| # | Mistral's finding | Resolution |
|---|-------------------|------------|
| 1 | de: space before `…` | Not changed: the space is right. German sets one before an ellipsis that stands for left-out words and none only inside a cut-off word. Core's German catalogue mostly does the same (52 entries with the space, 21 without). |
| 2 | de: stand-alone short months have periods | Not changed. These names are only shown next to a year, in the mini month's heading, where `Dez. 2026` is the usual German form. |
| 3 | es/it: `Compact` / `Detailed` are feminine | Not changed: they name a widget view, and "vista" is feminine in both languages. |
| 4 | pl: mixed gender | Not changed: two different nouns. The statuses describe an event ("wydarzenie", neuter), the view names a view ("widok", masculine). |
| 5 | ru: `не бывает` is indirect | Fixed: `у текстового участника не должно быть привязки`. |
| 6 | `phoenix_live_calendar ~> 0.2` admits untested versions | Fixed: `~> 0.5` in `mix.exs`, AGENTS.md and the CHANGELOG. `phoenix_kit_bookings` (`~> 0.5`) and `phoenix_kit_projects` (`~> 0.3`) still resolve with it. One correction: `layers` and `ongoing` exist from 0.3.0, not 0.5.x. The untested layout is the reason for the raise. |

This closes finding 2 of this review. It also closes "`mix hex.build`" under
Not done: Mistral unpacked the package and found all 10 locales. A browser
check and native-speaker proofreading are still not done.
