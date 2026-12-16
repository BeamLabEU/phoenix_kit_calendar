# Follow-up: PR #11 — own Gettext backend

PR #11 was merged into `main` on 2026-12-16 (`dfdd6ea`) together with the fix
commit from `CLAUDE_REVIEW.md` (`8b7b390`). That review was written before the
merge, so its "Where the fixes are" section describes the state before it.

| Finding (`CLAUDE_REVIEW.md`) | Severity | Resolution |
|------------------------------|----------|------------|
| The timezone notice turned change tracking off | NITPICK | Fixed in `8b7b390`: `tz_notice/4` takes its values, the template names the assigns |
| The notice the PR rewrote had no test | NITPICK | Fixed in `8b7b390`: a render test per locale (`en`, `ru`) in `web/i18n_render_test.exs` |
| AGENTS.md lists neither new file | NITPICK | Fixed in `8b7b390`: `gettext.ex`, `web/texts.ex` and the `gettext` dep added |
| The AST scan can flag strings nobody reads | IMPROVEMENT - MEDIUM | Not fixed, by decision: `lib/` has no such string and `@allow` covers one if it appears |
| One user read per notified participant | NITPICK | Not fixed, by decision: a handful of reads after the commit, not worth batching |
| The PR description is stale in three places | NITPICK | Not fixed: the description is the author's; code and AGENTS.md are right |

## Validation on `main` after the merge

`mix precommit` passes and `mix test` passes (313 tests with the database,
0 failures).
