defmodule PhoenixKitCalendar.SchemaPrefixConformanceTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Guards the runtime half of named-schema (`--prefix`) support: every
  table-backed schema must `use PhoenixKit.SchemaPrefix` so its queries
  target the schema core's migrations installed into. A schema missing
  it silently falls back to `search_path` resolution — invisible on
  public installs, broken on prefixed ones.

  Raw SQL (fragments, `to_regclass` lookups) cannot inherit the schema's
  prefix, so it must interpolate it explicitly (`\#{@qualifier}table`, where
  `@qualifier` is `"prefix."` or `""` when no prefix is configured);
  schemaless `from(x in "table")` sources must run with `prefix:` passed
  to the repo call. Both are scanned for below.
  """

  # The chain and the generated manifest qualify through their own
  # `prefix` argument; everything else is runtime SQL.
  @sql_files ~w(lib/phoenix_kit_calendar/events.ex lib/phoenix_kit_calendar/sources.ex)

  test "every table-backed schema uses PhoenixKit.SchemaPrefix" do
    offenders =
      Path.wildcard("lib/**/*.ex")
      |> Enum.filter(fn path ->
        content = File.read!(path)

        String.contains?(content, ~s[schema "phoenix_kit]) and
          not String.contains?(content, "use PhoenixKit.SchemaPrefix")
      end)

    assert offenders == [],
           "table-backed schemas missing `use PhoenixKit.SchemaPrefix` " <>
             "(add it right after `use Ecto.Schema`): #{inspect(offenders)}"
  end

  test "raw SQL in lib/ qualifies every phoenix_kit_* table with the schema prefix" do
    # A bare `FROM phoenix_kit_…` / `to_regclass('phoenix_kit_…')` resolves
    # through search_path; the qualified form is `#{@qualifier}phoenix_kit_…`
    # (or a `?` parameter), which this pattern does not match.
    bare = ~r/\b(?:FROM|JOIN|INTO|UPDATE|TABLE|to_regclass\()\s*['"]?phoenix_kit_/i

    offenders =
      for path <- @sql_files,
          {line, number} <- path |> File.read!() |> String.split("\n") |> Enum.with_index(1),
          line =~ bare,
          do: "#{path}:#{number}: #{String.trim(line)}"

    assert offenders == [],
           "unqualified raw-SQL table reference (interpolate `\#{@qualifier}` " <>
             "or pass the name as a parameter):\n" <> Enum.join(offenders, "\n")
  end

  test "every schemaless source query in lib/ runs with the prefix passed to the repo" do
    # Each `from(x in "phoenix_kit_…")` is schemaless, so the query itself
    # carries no prefix — the repo call must get `prefix: sql_prefix()`.
    # Counts must match: one prefixed repo call per schemaless source.
    offenders =
      for path <- @sql_files,
          content = File.read!(path),
          sources = length(Regex.scan(~r/from\(\w+ in "phoenix_kit_/, content)),
          prefixed =
            length(Regex.scan(~r/repo\(\)\.(?:all|one)\(prefix: sql_prefix\(\)\)/, content)),
          sources > prefixed,
          do: "#{path}: #{sources} schemaless sources but #{prefixed} prefixed repo calls"

    assert offenders == [],
           "a schemaless `from(x in \"phoenix_kit_…\")` without `prefix: sql_prefix()` " <>
             "on its repo call resolves through search_path on a --prefix install: " <>
             Enum.join(offenders, "\n")
  end

  test "an unset prefix stays unset in lib/ (no \"public\" default)" do
    # The schemas compile `@schema_prefix nil` when no prefix is configured,
    # so their queries resolve through search_path. Raw SQL and schemaless
    # sources must do the same: a `|| "public"` default would send them to
    # another schema than the schemas on an install whose tables are found
    # through search_path.
    offenders =
      for path <- Path.wildcard("lib/**/*.ex"),
          File.read!(path) =~ ~r/compile_env\(:phoenix_kit, :prefix\)\s*\|\|/,
          do: path

    assert offenders == [], "prefix defaulted instead of left nil: #{inspect(offenders)}"
  end
end
