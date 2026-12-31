# The merged PRs against core 3.15.0

- **Reviewer:** Claude
- **Date:** 2026-12-31
- **Scope:** the merged PRs that call core (#8, #9, #10, #11), read against
  core's diff `v3.14.1..v3.15.0` in the files this module uses. The floor moves
  to `>= 3.15.0 and < 4.0.0` in the same change.

| PR | Result on core 3.15.0 |
|---|---|
| #8 Activity logging | No change needed. `Activity.log` now answers `{:error, :rollback}` inside a transaction that takes no more queries; this module logs after the commit and ignores the return value |
| #9 External sources | One bug and one improvement, fixed: see its `CLAUDE_REVIEW.md`, second review |
| #10 Dependency updates | Superseded by the current lock |
| #11 Own Gettext backend | One improvement, fixed: see its `CLAUDE_REVIEW.md`, second review |

PR #12 (core's `ModuleChain`) is still open; see its folder.

## The floor

`mix.exs`, `mix.lock`, `README.md`, `AGENTS.md` and
`test/core_pin_conformance_test.exs`. 3.15.0 is a hard floor, not only the
tested one: `Web.WhenText` calls `Utils.Date.for_viewer/3`, which 3.14.1 does
not have. In the lock core brings `bcrypt_elixir` 4.0, `leaf` 0.18.3 and patch
updates; this module calls none of them.

## Left as it is

- `expected_schema.ex` keeps its own copy of the `materialize_*` functions. Core
  says files generated earlier work unchanged and switch over the next time they
  are regenerated, which is when the chain gets a V2.
- `csp_inline_tags_test.exs` keeps its scan. Core's new `PhoenixKit.Test.CSP`
  checks rendered HTML against a response's policy; this test scans source files
  and handler attributes, which that helper does not cover.
