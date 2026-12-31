# Follow-up: PR #12 — core's ModuleChain

Core 3.15.0 (2026-12-31) ships `PhoenixKit.Migrations.ModuleChain`, and `main`
requires `>= 3.15.0` since `3c4aab2`. The fixes below are one commit on top of
the PR head (`5681f19`) merged with that `main`.

| Finding (`CLAUDE_REVIEW.md`) | Severity | Resolution |
|---|---|---|
| Nothing in the chain works on the core the module allows | BUG - HIGH | Resolved by the 3.15.0 floor on `main` |
| The change the PR is for has no test here | IMPROVEMENT - MEDIUM | Fixed: `migrations_unreadable_test.exs` |
| `:needs_unreleased_core` protects nothing and will hide the tests | IMPROVEMENT - MEDIUM | Fixed: the tag and the exclusion are removed, the version tests run by default |
| Leftovers of the old copies | NITPICK | Fixed: docs and tests name the new guard, both marker writes go through `ModuleChain.version_comment/3`, `AGENTS.md` describes the reader |
| The stated risk does not apply to this module | NITPICK | No change: the PR text is the author's |

## Validation

On core 3.15.0 from Hex: 335 tests, 0 failures; `mix precommit` passes.
