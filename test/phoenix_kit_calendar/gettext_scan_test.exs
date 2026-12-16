defmodule PhoenixKitCalendar.GettextScanTest do
  @moduledoc """
  Source scans that keep the module's text in its own catalogue:

    * no module in `lib/` points at core's backend (the `:live_view` macro
      does, so `CalendarLive` re-points it — checked here by its source order);
    * no HEEx text node, and no literal `title`/`aria-label`/`placeholder`/`alt`
      attribute, in `lib/**/web` carries words outside `gettext`.

  Pure source reads: no database needed.
  """
  use ExUnit.Case, async: true

  @lib Path.expand("../../lib", __DIR__)

  # Brand names and symbols that need no translation, as they appear in a text
  # node. Add a word here only with a reason.
  @text_allow []

  # `title="Close"`, not `title={gettext("Close")}` (no `{` after the quote).
  @literal_attr ~r/\b(?:title|aria-label|placeholder|alt|data-tip)="[^"{]*[[:alpha:]]{2,}[^"{]*"/

  defp ex_files, do: Path.wildcard(Path.join(@lib, "**/*.ex"))
  defp web_files, do: Path.wildcard(Path.join(@lib, "**/web/**/*.ex"))

  test "no module uses core's gettext backend" do
    offenders =
      for file <- ex_files(),
          File.read!(file) =~ "backend: PhoenixKitWeb.Gettext",
          do: Path.relative_to(file, @lib)

    assert offenders == []
  end

  test "CalendarLive re-points the :live_view macro's gettext at the module's backend" do
    source = File.read!(Path.join(@lib, "phoenix_kit_calendar/web/calendar_live.ex"))

    {macro_at, _} = :binary.match(source, "use PhoenixKitWeb, :live_view")
    {own_at, _} = :binary.match(source, "use Gettext, backend: PhoenixKitCalendar.Gettext")
    assert own_at > macro_at
  end

  test "every file calling gettext names the module's backend" do
    offenders =
      for file <- ex_files(),
          source = File.read!(file),
          source =~ ~r/\b(?:gettext|ngettext|pgettext|gettext_noop)\(/,
          not (source =~ "backend: PhoenixKitCalendar.Gettext"),
          do: Path.relative_to(file, @lib)

    assert offenders == []
  end

  describe "HEEx templates" do
    test "carry no text outside gettext" do
      offenders =
        for file <- web_files(),
            {line, text} <- text_nodes(File.read!(file)),
            text not in @text_allow,
            do: "#{Path.relative_to(file, @lib)}:#{line}: #{inspect(text)}"

      assert offenders == []
    end

    test "carry no literal title, aria-label, placeholder or alt" do
      offenders =
        for file <- web_files(),
            {line, attr} <- literal_attrs(File.read!(file)),
            do: "#{Path.relative_to(file, @lib)}:#{line}: #{attr}"

      assert offenders == []
    end
  end

  # The scanner's own check: it must see a text node when there is one.
  test "the scanner finds untranslated text and literal attributes" do
    heex = fn inner -> "~H\"\"\"\n" <> inner <> "\n\"\"\"" end

    assert [{_, "Hello there"}] = text_nodes(heex.("<p>Hello there</p>"))
    assert [] = text_nodes(heex.(~S|<p>{gettext("Hello there")}</p>|))
    assert [] = text_nodes(heex.(~S|<p class="a b">{@x} <%!-- a comment --%></p>|))
    assert [{_, ~S|title="Close"|}] = literal_attrs(heex.(~S|<a title="Close"></a>|))
    assert [] = literal_attrs(heex.(~S|<a title={gettext("Close")}></a>|))
  end

  test "the scanner reads the real templates" do
    counts =
      for file <- web_files(), do: {Path.basename(file), length(templates(File.read!(file)))}

    assert {"calendar_live.ex", 3} in counts
    assert {"upcoming_widget.ex", 1} in counts
    assert {"today_agenda_widget.ex", 1} in counts
    assert {"mini_month_widget.ex", 1} in counts
  end

  # ── scanner ────────────────────────────────────────────────────────────────

  # The bodies of every `~H"""` heredoc in a source file, with the line of the
  # body's first line.
  defp templates(source) do
    ~r/~H"""\n(.*?)\n\s*"""/s
    |> Regex.scan(source, return: :index)
    |> Enum.map(fn [_, {start, len}] ->
      line = source |> binary_part(0, start) |> String.split("\n") |> length()
      {line, binary_part(source, start, len)}
    end)
  end

  defp text_nodes(source) do
    for {first_line, body} <- templates(source),
        {text, offset} <- body |> strip() |> text_runs(),
        text =~ ~r/[[:alpha:]]{2,}/,
        do: {first_line + offset, text}
  end

  defp literal_attrs(source) do
    for {first_line, body} <- templates(source),
        {text, idx} <- body |> String.replace(~r/<%!--.*?--%>/s, &blank/1) |> lines(),
        [attr | _] <- Regex.scan(@literal_attr, text),
        do: {first_line + idx, attr}
  end

  defp lines(text), do: text |> String.split("\n") |> Enum.with_index()

  # Replaces everything that is not template text with spaces (newlines kept,
  # so line numbers hold): HEEx comments, `<style>` bodies, `<% %>` blocks,
  # `{...}` expressions (nesting and quoted braces respected) and tags.
  defp strip(body) do
    body
    |> String.replace(~r/<%!--.*?--%>/s, &blank/1)
    |> String.replace(~r/<style\b.*?<\/style>/s, &blank/1)
    |> String.replace(~r/<%.*?%>/s, &blank/1)
    |> blank_braces()
    |> String.replace(~r/<\/?[A-Za-z.:][^>]*>/s, &blank/1)
  end

  defp blank(match), do: String.replace(match, ~r/[^\n]/, " ")

  # `{...}` expressions: depth counted, braces inside a quoted string skipped.
  defp blank_braces(text), do: blank_braces(text, 0, nil, [])

  defp blank_braces(<<>>, _depth, _quote, acc), do: acc |> Enum.reverse() |> IO.iodata_to_binary()

  defp blank_braces(<<c, rest::binary>>, 0, nil, acc) when c == ?{,
    do: blank_braces(rest, 1, nil, [" " | acc])

  defp blank_braces(<<c, rest::binary>>, 0, nil, acc),
    do: blank_braces(rest, 0, nil, [<<c>> | acc])

  defp blank_braces(<<?\\, _, rest::binary>>, depth, quote, acc) when depth > 0,
    do: blank_braces(rest, depth, quote, ["  " | acc])

  defp blank_braces(<<?", rest::binary>>, depth, nil, acc) when depth > 0,
    do: blank_braces(rest, depth, ?", [" " | acc])

  defp blank_braces(<<?", rest::binary>>, depth, ?", acc) when depth > 0,
    do: blank_braces(rest, depth, nil, [" " | acc])

  defp blank_braces(<<?{, rest::binary>>, depth, nil, acc) when depth > 0,
    do: blank_braces(rest, depth + 1, nil, [" " | acc])

  defp blank_braces(<<?}, rest::binary>>, depth, nil, acc) when depth > 0,
    do: blank_braces(rest, depth - 1, nil, [" " | acc])

  defp blank_braces(<<?\n, rest::binary>>, depth, quote, acc) when depth > 0,
    do: blank_braces(rest, depth, quote, ["\n" | acc])

  defp blank_braces(<<_, rest::binary>>, depth, quote, acc) when depth > 0,
    do: blank_braces(rest, depth, quote, [" " | acc])

  # Non-blank runs per line, as {trimmed text, zero-based line offset}.
  defp text_runs(stripped) do
    stripped
    |> String.split("\n")
    |> Enum.with_index()
    |> Enum.map(fn {text, idx} -> {String.trim(text), idx} end)
    |> Enum.reject(fn {text, _} -> text == "" end)
  end
end
