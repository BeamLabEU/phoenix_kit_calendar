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
