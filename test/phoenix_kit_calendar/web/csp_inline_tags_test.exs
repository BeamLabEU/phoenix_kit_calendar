defmodule PhoenixKitCalendar.Web.CSPInlineTagsTest do
  @moduledoc """
  What this module renders has to pass a host's nonce Content-Security-Policy
  (`script-src 'self' 'nonce-…'`): every inline `<script>` / `<style>` in `lib/` carries the
  nonce (`PhoenixKitWeb.CSP.nonce/1`) and nothing carries an inline event handler
  (no nonce covers an attribute). Modelled on core's `PhoenixKitWeb.CSPInlineTagsTest`.

  The module has no JavaScript of its own: `js_sources/0` ships the bundle of the
  `phoenix_live_calendar` library. That library is not patched here, so its source and its
  bundle are scanned as they are resolved: an upgrade that brings an inline handler or an
  unstamped `<style>` fails this file instead of a host's policy.

  No exemptions: the module renders no cached document and no e-mail.
  """
  # async: false — the rendered-widget tests set `:csp_nonce_assign_key`, global env.
  use ExUnit.Case, async: false

  @doc_heredoc ~r/@(?:moduledoc|doc|typedoc)\s+(?:~[sS])?"""\n.*?\n\s*"""/s
  @tag_opening ~r/<(script|style)\b[^>]*>/s

  # `onclick="…"`, `onclick='…'`, `onclick={…}`, and the same with spaces around `=` for the
  # events a browser knows (a bare `on\w+ =` would also match Elixir like `only = "x"`).
  @events ~w(click dblclick change input submit reset invalid select focus blur focusin focusout
             keydown keyup keypress load error scroll wheel resize toggle contextmenu copy cut
             paste drop mousedown mouseup mouseover mouseout mousemove mouseenter mouseleave
             touchstart touchend touchmove pointerdown pointerup pointermove
             dragstart dragend dragover dragenter dragleave animationend transitionend)
  @handler Regex.compile!("\\son[a-z]+=[\"'{]|\\son(?:#{Enum.join(@events, "|")})\\s*=\\s*[\"'{]")
  @js_url ~r/\b(?:href|src|action|formaction)\s*=\s*["'{]\s*["']?\s*javascript:/i

  test "no inline <script> or <style> in lib/ is written without a nonce" do
    offenders =
      for path <- Path.wildcard("lib/**/*.{ex,heex}"),
          {opening, number} <- tag_openings(path),
          not String.contains?(opening, "src="),
          not (opening =~ "CSP.nonce("),
          do: "#{path}:#{number}"

    assert offenders == [],
           "inline tags without `nonce={CSP.nonce(kind)}` (PhoenixKitWeb.CSP):\n" <>
             Enum.join(offenders, "\n")
  end

  test "the scan sees the widgets' <style> tags" do
    for widget <- ~w(upcoming_widget today_agenda_widget) do
      assert [{opening, _line}] = tag_openings("lib/phoenix_kit_calendar/web/#{widget}.ex")
      assert opening =~ "<style" and opening =~ "CSP.nonce(:style)"
    end
  end

  test "no markup in lib/ carries an inline event handler" do
    assert handler_offenders(Path.wildcard("lib/**/*.{ex,heex}")) == [],
           "inline handlers (no nonce covers them; use a `phx-` binding or a " <>
             "`Phoenix.LiveView.JS` command)"
  end

  test "the handler scan matches what it is for" do
    assert ~s(  <form onsubmit="return false;">) =~ @handler
    assert ~s(  <a onclick={@x}>) =~ @handler
    assert ~s|  <a href="javascript:void(0)">| =~ @js_url
    refute ~s(  <form phx-submit={%JS{}} phx-change="search_people">) =~ @handler
    refute ~s(    only = "x") =~ @handler
  end

  describe "the phoenix_live_calendar library, as resolved" do
    setup do
      dep = Mix.Project.deps_paths()[:phoenix_live_calendar]
      assert is_binary(dep), "phoenix_live_calendar is a dependency of this package"
      %{dep: dep}
    end

    test "renders no inline tag and no inline handler", %{dep: dep} do
      files = Path.wildcard(Path.join(dep, "lib/**/*.{ex,heex}"))
      assert files != []

      tags =
        for path <- files,
            {opening, number} <- tag_openings(path),
            not String.contains?(opening, "src="),
            do: "#{path}:#{number}"

      assert tags == [], "the library renders an inline tag; it cannot carry the host's nonce"
      assert handler_offenders(files) == []
    end

    test "its bundle builds no handler markup and creates no <style> or <script>", %{dep: dep} do
      [%{file: file}] = PhoenixKitCalendar.js_sources()
      bundle = Path.join([dep, "priv", file])
      assert File.exists?(bundle)

      offenders =
        for {line, number} <- bundle |> File.read!() |> String.split("\n") |> Enum.with_index(1),
            not (line =~ ~r{^\s*(//|/?\*)}),
            line =~ ~r/\son[a-z]+=\\?["']/ or line =~ ~r/javascript:/i or
              line =~ ~r/createElement\(["'](?:style|script)["']\)/ or
              line =~ ~r/["'`]<(?:style|script)\b/,
            do: "#{bundle}:#{number}"

      assert offenders == [], Enum.join(offenders, "\n")
    end
  end

  describe "the widgets' <style>, rendered" do
    setup do
      previous = Application.get_env(:phoenix_kit, :csp_nonce_assign_key)

      on_exit(fn ->
        if previous,
          do: Application.put_env(:phoenix_kit, :csp_nonce_assign_key, previous),
          else: Application.delete_env(:phoenix_kit, :csp_nonce_assign_key)
      end)
    end

    test "carries no nonce attribute when the host set none" do
      Application.delete_env(:phoenix_kit, :csp_nonce_assign_key)
      PhoenixKitWeb.CSP.put_nonces(Plug.Test.conn(:get, "/"))

      for {_widget, html} <- rendered_widgets() do
        assert html =~ "<style"
        refute html =~ "nonce="
      end
    end

    test "carries the nonce core read from the request" do
      Application.put_env(:phoenix_kit, :csp_nonce_assign_key, :csp_nonce)

      Plug.Test.conn(:get, "/")
      |> Plug.Conn.assign(:csp_nonce, "n0nce")
      |> PhoenixKitWeb.CSP.put_nonces()

      for {widget, html} <- rendered_widgets() do
        assert html =~ ~s(<style nonce="n0nce">), "#{inspect(widget)} renders no nonce"
      end
    end
  end

  # The two widgets with a <style>, their `render/1` given an event list so the
  # styled branch (not the empty state) is what comes out — no database needed.
  defp rendered_widgets do
    event = %PhoenixKitCalendar.Schemas.Event{
      uuid: "019a0000-0000-7000-8000-000000000001",
      title: "Standup",
      all_day: true,
      starts_on: Date.utc_today(),
      ends_on: Date.add(Date.utc_today(), 1),
      status: "active"
    }

    for widget <- [
          PhoenixKitCalendar.Web.UpcomingWidget,
          PhoenixKitCalendar.Web.TodayAgendaWidget
        ] do
      assigns = %{
        id: "w",
        events: [event],
        limit: 5,
        show_location: true,
        today: Date.utc_today(),
        view: "detailed",
        scope: nil,
        viewer_tz: "Etc/UTC"
      }

      {widget, assigns |> widget.render() |> Phoenix.LiveViewTest.rendered_to_string()}
    end
  end

  defp handler_offenders(paths) do
    for path <- paths,
        {line, number} <- path |> File.read!() |> code_lines(),
        not (line =~ ~r/^\s*(#|iex>|\.\.\.>)/),
        line =~ @handler or line =~ @js_url,
        do: "#{path}:#{number}"
  end

  # Every opening `<script …>` / `<style …>` of the file with the line it starts on.
  defp tag_openings(path) do
    source = path |> File.read!() |> markup_source()

    for [{start, length}] <- Regex.scan(@tag_opening, source, return: :index, capture: :first) do
      line = source |> binary_part(0, start) |> String.split("\n") |> length()
      {binary_part(source, start, length), line}
    end
  end

  # The source with what is not markup blanked, line numbers kept: documentation, HEEx
  # comments and Elixir comment lines (a tag there is prose).
  defp markup_source(source) do
    blank = fn text -> String.replace(text, ~r/[^\n]/, "") end

    source
    |> then(&Regex.replace(@doc_heredoc, &1, blank))
    |> then(&Regex.replace(~r/<%!--.*?--%>/s, &1, blank))
    |> then(&Regex.replace(~r/^[ \t]*#[^\n]*$/m, &1, ""))
  end

  # Lines of the file with `@moduledoc`/`@doc` heredocs blanked: a tag in documentation is an
  # example, not markup.
  defp code_lines(source) do
    @doc_heredoc
    |> Regex.replace(source, fn doc -> String.replace(doc, ~r/[^\n]/, "") end)
    |> String.split("\n")
    |> Enum.with_index(1)
  end
end
