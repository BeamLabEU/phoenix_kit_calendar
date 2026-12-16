defmodule PhoenixKitCalendar.GettextAstScanTest do
  @moduledoc """
  An AST scan of every string literal under `lib/` that ends up as text a
  person reads, so a word cannot ship outside the catalogue. It covers the
  shapes a regex over the templates misses:

    * `{"literal"}` and `{if x, do: "A", else: "B"}` in a template body, and
      `<%= "literal" %>`, also in a single-line `~H"…"`;
    * label-like attributes (`label=`, `*_label=`, `title=`, `aria-label=`,
      `placeholder=`, `alt=`, `data-tip=`, `phx-disable-with=`, `data-confirm=`),
      written as a plain string or as an expression;
    * outside templates: a `label:`/`description:`/`name:`/`message:`/… value,
      a `put_flash/3` message, and a flash or label bound to a variable.

  Only RESULT positions count (the value itself, a branch of `if`/`case`/`cond`,
  a `<>` operand or an interpolated string), never an argument of some other
  call, so a CSS class, an id or a format string is not mistaken for text.
  The first tests feed the scanner a snippet per shape and expect it to fire:
  a scanner that finds nothing would pass every real file.

  Pure source reads: no database needed.
  """
  use ExUnit.Case, async: true

  @lib Path.expand("../../lib", __DIR__)

  # Keys whose value is shown to a person (keyword/map pairs in code).
  @text_keys ~w(label description name title placeholder message text category hint
                tooltip subtitle empty_text)a

  # Variables that carry text a person reads.
  @text_vars ~w(flash label message msg notice title text description)a

  # Template attributes whose value is shown to a person.
  @attr_names ~w(label title aria-label placeholder alt data-tip phx-disable-with
                 data-confirm tooltip description text)
  @attr_suffixes ["_label"]

  @gettext_calls ~w(gettext dgettext pgettext dpgettext ngettext dngettext npgettext
                    gettext_noop dgettext_noop pgettext_noop)a

  # Words that need no translation, as they appear in a literal. Add one only
  # with a reason.
  @allow []

  # ── the scanner finds every shape ─────────────────────────────────────────

  describe "the scanner fires on" do
    test "a literal in a template expression" do
      assert [_] = scan(~S|~H"""
             <p>{"Hello there"}</p>
             """|)
    end

    test "a literal in a branch of if inside an expression" do
      assert [_, _] = scan(~S|~H"""
             <p>{if @x, do: "Open now", else: "Closed now"}</p>
             """|)
    end

    test "a literal inside <%= %>" do
      assert [_] = scan(~S|~H"""
             <p><%= "Hello there" %></p>
             """|)
    end

    test "a single-line ~H" do
      assert [_] = scan(~S|def f(assigns), do: ~H'<p>{"Hello there"}</p>'|)
    end

    test "a label= attribute, plain or as an expression" do
      assert [_] = scan(~S|~H"""
             <.thing label="Hello there" />
             """|)

      assert [_] = scan(~S|~H"""
             <.thing label={"Hello there"} />
             """|)
    end

    test "a *_label= attribute" do
      assert [_] = scan(~S|~H"""
             <.thing no_matches_label="No matches" />
             """|)
    end

    test "phx-disable-with and data-confirm" do
      assert [_] = scan(~S|~H"""
             <button phx-disable-with="Saving…">x</button>
             """|)

      assert [_] = scan(~S|~H"""
             <button data-confirm="Are you sure?">x</button>
             """|)
    end

    test "title, aria-label, placeholder, alt" do
      template = ~S'''
      ~H"""
      <img ATTR="Some words" />
      """
      '''

      for attr <- ~w(title aria-label placeholder alt) do
        assert [_] = scan(String.replace(template, "ATTR", attr)), attr
      end
    end

    test "a label: value outside a template, also in a nested map" do
      assert [_] = scan(~S|def f, do: %{label: "Hello there"}|)
      assert [_] = scan(~S|def f, do: [views: [%{key: "a", name: "Detailed"}]]|)
    end

    test "a put_flash message" do
      assert [_] = scan(~S|def f(s), do: put_flash(s, :error, "Could not save")|)
      assert [_] = scan("def f(s), do: s |> put_flash(:info, \"Saved\")")
    end

    test "a flash bound to a variable, then passed on" do
      assert [_] = scan(~S|def f(s) do
               flash = "Could not save"
               put_flash(s, :error, flash)
             end|)
    end

    test "a string built with <> or an interpolation" do
      assert [_] = scan(~S|def f(n), do: %{label: "Hello " <> n}|)
      assert [_] = scan(~S|def f(n), do: %{label: "Hello #{n}"}|)
    end
  end

  describe "the scanner is quiet on" do
    test "text routed through gettext, in every helper" do
      assert [] = scan(~S|~H"""
             <p>{gettext("Hello there")}</p>
             <.thing label={gettext("Hello there")} title={gettext("Close")} />
             <p>{if @x, do: gettext("Open"), else: gettext("Closed")}</p>
             """|)

      assert [] =
               scan(
                 ~S|def f, do: %{label: gettext_noop("Hello there"), name: pgettext("c", "Mon")}|
               )

      assert [] = scan(~S|def f(s), do: put_flash(s, :error, gettext("Could not save"))|)
    end

    test "classes, ids, events and other markup values" do
      assert [] = scan(~S|~H"""
             <div class="btn btn-primary" id="calendar-grid" phx-click="save_event" type="button">
               <input name="owner" value="all" />
               <span class={if @x, do: "text-error", else: "text-success"}>{@n}</span>
             </div>
             """|)
    end

    test "arguments of other calls" do
      assert [] = scan(~S|def f(d), do: %{label: format(d, "Y-m-d")}|)
      assert [] = scan(~S|def f(l), do: %{label: Enum.join(l, ", ")}|)
    end

    test "a bare word that needs no translation (the allowlist is empty today)" do
      assert @allow == []
    end
  end

  # ── the real source ───────────────────────────────────────────────────────

  test "no text a person reads sits outside gettext" do
    offenders =
      for file <- Path.wildcard(Path.join(@lib, "**/*.ex")),
          hit <- scan(File.read!(file)),
          do: "#{Path.relative_to(file, @lib)}: #{inspect(hit)}"

    assert offenders == []
  end

  test "an unwrapped literal injected into the real templates is found" do
    source = File.read!(Path.join(@lib, "phoenix_kit_calendar/web/calendar_live.ex"))
    assert scan(source) == []

    broken = String.replace(source, ~S|{gettext("No people match")}|, ~S|{"No people match"}|)
    assert broken != source
    assert scan(broken) == ["No people match"]
  end

  test "the scan sees every module (a vacuous glob would pass)" do
    files = Path.wildcard(Path.join(@lib, "**/*.ex"))
    assert length(files) >= 14
    assert Enum.any?(files, &String.ends_with?(&1, "web/calendar_live.ex"))
    assert Enum.any?(files, &String.ends_with?(&1, "calendar.ex"))
  end

  # ── scanner ────────────────────────────────────────────────────────────────

  # Returns the offending literals of one source, as strings.
  defp scan(source) do
    ast = Code.string_to_quoted!(source, columns: false)
    {_, acc} = Macro.prewalk(ast, [], &visit/2)

    acc
    |> Enum.reverse()
    |> Enum.reject(&(&1 in @allow))
  end

  # Template: scan its body; code: the keys, flashes and assignments.
  defp visit({:sigil_H, _, [{:<<>>, _, [body]}, _]} = node, acc) when is_binary(body),
    do: {node, Enum.reverse(template_hits(body)) ++ acc}

  defp visit({key, value} = node, acc) when key in @text_keys,
    do: {node, Enum.reverse(results(value)) ++ acc}

  defp visit({:put_flash, _, [_, _, msg]} = node, acc),
    do: {node, Enum.reverse(results(msg)) ++ acc}

  defp visit({:|>, _, [_, {:put_flash, _, [_, msg]}]} = node, acc),
    do: {node, Enum.reverse(results(msg)) ++ acc}

  defp visit({:=, _, [{var, _, ctx}, value]} = node, acc)
       when var in @text_vars and is_atom(ctx),
       do: {node, Enum.reverse(results(value)) ++ acc}

  defp visit(node, acc), do: {node, acc}

  # Literals in RESULT position of an expression: the value itself, the
  # branches of if/unless/case/cond, `<>` operands and interpolated strings.
  # Anything under another call (gettext included) is not text of ours.
  defp results(text) when is_binary(text), do: if(wordy?(text), do: [text], else: [])

  defp results({:<<>>, _, parts}),
    do:
      Enum.flat_map(parts, fn
        part when is_binary(part) -> results(part)
        _ -> []
      end)

  defp results({:<>, _, [a, b]}), do: results(a) ++ results(b)

  defp results({op, _, [_cond, branches]}) when op in [:if, :unless] and is_list(branches),
    do: Enum.flat_map(branches, fn {_k, v} -> results(v) end)

  defp results({:case, _, [_subject, [do: clauses]]}),
    do: Enum.flat_map(clauses, fn {:->, _, [_, body]} -> results(body) end)

  defp results({:cond, _, [[do: clauses]]}),
    do: Enum.flat_map(clauses, fn {:->, _, [_, body]} -> results(body) end)

  defp results({:__block__, _, exprs}) when exprs != [], do: results(List.last(exprs))
  defp results({call, _, _}) when call in @gettext_calls, do: []
  defp results(list) when is_list(list), do: Enum.flat_map(list, &results/1)
  defp results({key, value}) when is_atom(key), do: results(value)
  defp results({:%{}, _, pairs}), do: Enum.flat_map(pairs, &results/1)
  defp results(_other), do: []

  # Text a person reads: a phrase (words around a space) or a capitalised word.
  # An identifier (`text-white`, a table or constraint name, a format token) is
  # lower case with no space, so it never matches.
  defp wordy?(text),
    do: text =~ ~r/[[:alpha:]]{2,}[[:space:]]+[[:alpha:]]/u or text =~ ~r/\A\p{Lu}\p{L}+/u

  # ── templates ──────────────────────────────────────────────────────────────

  defp template_hits(body) do
    body =
      body
      |> String.replace(~r/<%!--.*?--%>/s, " ")
      |> String.replace(~r/<style\b.*?<\/style>/s, " ")

    plain_attr_hits(body) ++ expression_hits(body) ++ eex_hits(body)
  end

  # label="Some words": a static value of a text-bearing attribute.
  defp plain_attr_hits(body) do
    for [_, name, value] <- Regex.scan(~r/(?<![\w.:-])([\w:-]+)="([^"{]*)"/, body),
        text_attr?(name),
        wordy?(value),
        do: value
  end

  # {…} expressions: in the body they are text; as an attribute value they
  # are text only for a text-bearing attribute.
  defp expression_hits(body) do
    for {expr, attr} <- brace_expressions(body),
        attr == nil or text_attr?(attr),
        {:ok, ast} <- [Code.string_to_quoted(expr)],
        text <- results(ast),
        do: text
  end

  # <%= expr %> (a block opener like `<%= if x do %>` does not parse: skipped,
  # its branches are template text the node scan sees).
  defp eex_hits(body) do
    for [_, expr] <- Regex.scan(~r/<%=(.*?)%>/s, body),
        {:ok, ast} <- [Code.string_to_quoted(expr)],
        text <- results(ast),
        do: text
  end

  defp text_attr?(name),
    do: name in @attr_names or Enum.any?(@attr_suffixes, &String.ends_with?(name, &1))

  # `{...}` expressions with their attribute name when written `name={...}`,
  # nesting and braces inside quotes respected.
  defp brace_expressions(body), do: brace_expressions(body, [])

  defp brace_expressions(body, acc) do
    case :binary.match(body, "{") do
      :nomatch ->
        Enum.reverse(acc)

      {at, 1} ->
        before = binary_part(body, 0, at)
        rest = binary_part(body, at + 1, byte_size(body) - at - 1)
        {expr, after_expr} = take_expression(rest, 1, nil, [])

        attr =
          case Regex.run(~r/([\w:-]+)=\z/, before) do
            [_, name] -> name
            _ -> nil
          end

        brace_expressions(after_expr, [{expr, attr} | acc])
    end
  end

  defp take_expression(<<>>, _depth, _quote, acc),
    do: {IO.iodata_to_binary(Enum.reverse(acc)), ""}

  defp take_expression(<<?\\, c, rest::binary>>, depth, quote, acc),
    do: take_expression(rest, depth, quote, [<<?\\, c>> | acc])

  defp take_expression(<<?", rest::binary>>, depth, nil, acc),
    do: take_expression(rest, depth, ?", [~S|"| | acc])

  defp take_expression(<<?", rest::binary>>, depth, ?", acc),
    do: take_expression(rest, depth, nil, [~S|"| | acc])

  defp take_expression(<<?{, rest::binary>>, depth, nil, acc),
    do: take_expression(rest, depth + 1, nil, ["{" | acc])

  defp take_expression(<<?}, rest::binary>>, 1, nil, acc),
    do: {IO.iodata_to_binary(Enum.reverse(acc)), rest}

  defp take_expression(<<?}, rest::binary>>, depth, nil, acc),
    do: take_expression(rest, depth - 1, nil, ["}" | acc])

  defp take_expression(<<c, rest::binary>>, depth, quote, acc),
    do: take_expression(rest, depth, quote, [<<c>> | acc])
end
