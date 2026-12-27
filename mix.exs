defmodule PhoenixKitCalendar.MixProject do
  use Mix.Project

  @version "0.6.0"
  @source_url "https://github.com/BeamLabEU/phoenix_kit_calendar"

  def project do
    [
      app: :phoenix_kit_calendar,
      version: @version,
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),

      # Hex
      description:
        "Calendar module for PhoenixKit — personal calendars per user with " <>
          "fine-grained view/edit permissions for other users' calendars",
      package: package(),

      # Dialyzer
      dialyzer: [plt_add_apps: [:phoenix_kit], ignore_warnings: ".dialyzer_ignore.exs"],

      # Docs
      name: "PhoenixKitCalendar",
      source_url: @source_url,
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger, :gettext, :phoenix_kit]
    ]
  end

  # test/support/ is compiled only in :test so LiveCase and TestRepo
  # don't leak into the published package.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp aliases do
    [
      quality: ["format", "credo --strict", "dialyzer"],
      "quality.ci": ["format --check-formatted", "credo --strict", "dialyzer"],
      precommit: [
        "compile --force --warnings-as-errors",
        # Extraction forces a second compile; a fresh VM keeps the redacted
        # structs from compiling against an already consolidated Inspect.
        "cmd mix gettext.extract --check-up-to-date",
        "deps.unlock --check-unused",
        # Scan for retired Hex deps. Run via `cmd` so Hex bootstraps in a fresh
        # process — the hex.* archive tasks aren't resolvable via Mix.Task.run
        # inside an alias.
        "cmd mix hex.audit",
        "quality.ci"
      ],
      "test.setup": [
        "ecto.create --quiet -r PhoenixKitCalendar.Test.Repo"
      ],
      "test.reset": [
        "ecto.drop --quiet -r PhoenixKitCalendar.Test.Repo",
        "test.setup"
      ]
    ]
  end

  # phoenix_kit deps resolve from Hex by default. For cross-repo work against a
  # local checkout, export <APP>_PATH — e.g. PHOENIX_KIT_PATH=../phoenix_kit or
  # PHOENIX_LIVE_CALENDAR_PATH=../phoenix_live_calendar. Unset => the published
  # pin, so mix hex.publish is unaffected.
  defp pk_dep(app, requirement, opts \\ []) do
    env_var = String.upcase(Atom.to_string(app)) <> "_PATH"

    case System.get_env(env_var) do
      nil when opts == [] -> {app, requirement}
      nil -> {app, requirement, opts}
      path -> {app, [path: path, override: true] ++ opts}
    end
  end

  defp deps do
    [
      # PhoenixKit provides the Module behaviour, Settings, auth Scope, and
      # the V141 calendar-events migration.
      # Floor 3.14.0, the core this release is built and tested against.
      # `PhoenixKitWeb.CSP` (the nonce of inline tags), `TimeZone.for_viewer/1`
      # / `date_start/2` / `local_date/2` and `RecipientLocale.for_rendering/1`
      # are called directly, not feature-detected. The ceiling is open through
      # core 3.x (see test/core_pin_conformance_test.exs).
      pk_dep(:phoenix_kit, ">= 3.14.0 and < 4.0.0"),

      # The server-rendered calendar component (month view etc.).
      pk_dep(:phoenix_live_calendar, "~> 0.5"),

      # Test-only: the participant sources read `phoenix_kit_staff_people`,
      # `phoenix_kit_locations` and the CRM contact and company tables, which
      # the Staff, Locations and CRM chains own. The test helper runs all
      # three (PHOENIX_KIT_STAFF_PATH / _LOCATIONS_PATH / _CRM_PATH point at
      # checkouts); hosts without them get the sources' runtime fallbacks.
      pk_dep(:phoenix_kit_staff, "~> 0.11", only: :test),
      pk_dep(:phoenix_kit_locations, "~> 0.8", only: :test),
      pk_dep(:phoenix_kit_crm, "~> 0.18", only: :test),

      # The module's own gettext backend (`PhoenixKitCalendar.Gettext`).
      {:gettext, "~> 1.0"},

      # LiveView is needed for the admin page.
      {:phoenix_live_view, "~> 1.1"},

      # Core's `jason` is optional since 3.14, so without a line here it comes only
      # through deeper deps and clashes with credo's dev/test-only one in `mix deps.get`.
      {:jason, "~> 1.4", optional: true},
      # Optional: add ex_doc for generating documentation
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},

      # Code quality
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},

      # HTML parser for Phoenix.LiveViewTest in LiveView tests
      {:lazy_html, ">= 0.1.0", only: :test}
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url},
      files: ~w(lib priv .formatter.exs mix.exs README.md CHANGELOG.md LICENSE)
    ]
  end

  defp docs do
    [
      main: "PhoenixKitCalendar",
      # Tags in this repo are bare version numbers, not v-prefixed — a "v" ref
      # points at a tag that does not exist and 404s every HexDocs source link.
      source_ref: @version
    ]
  end
end
