# PR #12 — Read the migration version through core's ModuleChain

- **Author:** Max Don (`mdon`)
- **State at review:** OPEN, head `5681f19` (one commit), mergeable into `main` at `c7916e3`
- **Reviewer:** Claude
- **Date:** 2026-12-31
- **Verdict:** the code is correct. Do not merge before the core release that
  ships `PhoenixKit.Migrations.ModuleChain`; the floor has to move in the same
  merge (first finding).

## Scope

`PhoenixKitCalendar.Migrations` drops its own marker reader, prefix check and
constraint guard and calls core's `ModuleChain` (core PR #1162) instead. The
marker format (`pkcal_schema:<N>`) stays. New `migrations_version_test.exs`;
`migrations_test.exs` accepts the new dollar tag; `test_helper.exs` excludes
`:needs_unreleased_core`.

## Verified

- **Same version for every marker.** Both readers answer 0 for an absent table
  and for a missing, foreign or malformed comment, and N for `pkcal_schema:N`.
  Core's `:unmarked_version` default (0) is what this chain needs, since V1
  adopts tables core created.
- **Core's callers handle the raise.** `Migrations.Modules.describe/2` rescues
  it and catches exits, giving a `:error` entry; the update task writes no
  migration for one. `Repair.module_version_state/2` answers `:unknown`, where
  the old 0 read as `:not_installed`.
- **The guard is the same check** (name, table, schema); only the dollar tag
  differs. The statements still build the same schema:
  `migrations_build_alone_test.exs` passes.
- **Prefix rules.** Core's are stricter (lower case, length cap), and core's own
  chain already refuses what they refuse. A bare string passed as opts used to
  read `public` silently; it is now used as the prefix.
- **Tests** against local core `bac482e70`, in a separate database, with
  `--include needs_unreleased_core`: 323 tests, 0 failures. `credo --strict` and
  `compile --force --warnings-as-errors` are clean. Dialyzer was not rerun on
  the branch.

## Findings

### BUG - HIGH (merge blocker) — nothing in the chain works on the core the module allows

The requirement is still `>= 3.14.1`, and 3.14.1, the newest release on Hex,
has no `ModuleChain`. Compiled against a released core, `migrations.ex` gives
undefined-function warnings (so `mix precommit` fails), and at run time every
entry point raises `UndefinedFunctionError`: `up/1`, `down/1`,
`up_statements/2`, both readers. A host on 3.14.1 would see the calendar as
unreadable in `mix phoenix_kit.update` and never get its migration.

The author says the same in the PR. It is recorded here because GitHub shows the
PR as mergeable with no failing check. To do in the merge, once core is released:

- the floor in `mix.exs` (requirement and comment), `mix.lock`, `README.md` and
  `AGENTS.md` (Depends-on line and the pin convention);
- `test/core_pin_conformance_test.exs`: `@must_admit`, `3.14.1` into the
  must-reject list, the moduledoc and the messages.

**Not fixed:** there is no released version to pin.

### IMPROVEMENT - MEDIUM — the change the PR is for has no test here

A failed read now raises instead of answering 0. No test in this repo covers
that: by the PR's own report, the new version tests pass against the old reader
too, so they pin what stayed the same, not what changed. Core tests its own
reader, not this module's use of it.

This file passes on the PR and fails (2 of 2) with the old `migrations.ex`. Add
it as `test/phoenix_kit_calendar/migrations_unreadable_test.exs`; it needs no
database:

```elixir
defmodule PhoenixKitCalendar.MigrationsUnreadableTest do
  @moduledoc """
  A catalog that cannot be read is never version 0: `mix phoenix_kit.update`
  answers a 0 by writing a migration that runs the chain from V1.
  """
  # Swaps the global `:phoenix_kit, :repo`.
  use ExUnit.Case, async: false

  alias PhoenixKitCalendar.Migrations

  defmodule ErrorRepo do
    def query(_sql, _params, _opts \\ []),
      do: {:error, %DBConnection.ConnectionError{message: "down"}}
  end

  defmodule ExitingRepo do
    def query(_sql, _params, _opts \\ []), do: exit(:noproc)
  end

  setup do
    previous = Application.fetch_env!(:phoenix_kit, :repo)
    on_exit(fn -> Application.put_env(:phoenix_kit, :repo, previous) end)
  end

  for repo <- [ErrorRepo, ExitingRepo] do
    test "a read through #{inspect(repo)} raises" do
      Application.put_env(:phoenix_kit, :repo, unquote(repo))

      assert_raise PhoenixKit.Migrations.ModuleChain.UnreadableError, fn ->
        Migrations.migrated_version_runtime()
      end
    end
  end
end
```

**Not applied:** it cannot land on `main` before the PR, and the branch is the
author's.

### IMPROVEMENT - MEDIUM — `:needs_unreleased_core` protects nothing and will hide the tests

The tag suits a feature the module can run without. Here `test_helper.exs`
itself calls the chain, so on a core without `ModuleChain` the setup lands in
its `rescue` and excludes every integration test as "could not connect", and
`migrations_test.exs` fails. On a core that has it, the ten version tests are
skipped unless someone passes `--include`. Remove the `@moduletag` and the
`test_helper.exs` block in the merge that raises the floor.

### NITPICK — leftovers of the old copies

- The moduledoc and the `up_statements/2` doc still say `DO $$`; the block is
  `DO $pk_guard$` now. The tests' `(?:pk_guard)?` can become a plain `pk_guard`
  once the floor moves.
- `up_statements/2` and `down_statements/2` still build the marker comment by
  hand. `ModuleChain.version_comment/3` writes the same string and would keep
  the writer and the reader on one format. Optional: the test pins the string.
- `AGENTS.md` ("Database & migrations") should say the version is read through
  core's `ModuleChain` and that a failed read raises.

### NITPICK — the stated risk does not apply to this module

The PR body and the commit message say a wrong 0 leads to a migration whose
rollback drops the tables. This chain's `down/1` never drops a table; it only
rewrites the marker, and `migrations_test.exs` pins that. Here a wrong 0 costs a
needless V1 migration, whose rollback clears the marker. The change is still
right; the severity is that of other modules.
