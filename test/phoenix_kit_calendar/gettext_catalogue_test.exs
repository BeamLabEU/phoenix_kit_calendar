defmodule PhoenixKitCalendar.GettextCatalogueTest do
  @moduledoc """
  The shipped catalogue is complete and well-formed in every language, so a
  string cannot ship half-translated. After adding or changing one:
  `mix gettext.extract --merge`, fill the new `msgstr` in every language but
  `en` (`en` stays empty: the msgid is the English text), clear every
  `#, fuzzy` the merge produced (Gettext ignores a fuzzy entry), then
  `mix format` and extract again so the references hold.

  Pure file reads plus lookups through the backend: no database needed.
  """
  use ExUnit.Case, async: true

  alias Expo.Message

  @root Path.expand("../../priv/gettext", __DIR__)
  @backend PhoenixKitCalendar.Gettext

  # Every shipped locale, read from the backend itself, so a language added
  # under priv/gettext is covered the day it appears.
  @locales Gettext.known_locales(@backend)
  @translated @locales -- ["en"]

  # nplurals per language. A locale missing here fails the plural-forms test:
  # add its count when you add the language.
  @plural_forms %{
    "en" => 2,
    "et" => 2,
    "ru" => 3,
    "uk" => 3,
    "de" => 2,
    "fr" => 2,
    "es" => 2,
    "it" => 2,
    "pl" => 3,
    "zh" => 1
  }

  test "ships every locale core ships, plus English" do
    # A module that declares its own backend is asked ONLY that backend for its
    # labels and flashes, so a language core has and this module lacks reads
    # English there.
    core = Gettext.known_locales(PhoenixKitWeb.Gettext)
    assert core -- @locales == []
    assert "en" in @locales
    assert length(@locales) >= 10
  end

  defp pot, do: Expo.PO.parse_file!(Path.join(@root, "default.pot"))

  defp po(locale),
    do: Expo.PO.parse_file!(Path.join([@root, locale, "LC_MESSAGES", "default.po"]))

  defp key(%{msgctxt: ctxt, msgid: id}),
    do: {ctxt && IO.iodata_to_binary(ctxt), IO.iodata_to_binary(id)}

  defp placeholders(text),
    do: ~r/%\{[a-z_]+\}/ |> Regex.scan(text) |> List.flatten() |> Enum.sort()

  defp forms(%Message.Singular{msgstr: msgstr}), do: [IO.iodata_to_binary(msgstr)]

  defp forms(%Message.Plural{msgstr: msgstr}),
    do: msgstr |> Enum.sort() |> Enum.map(fn {_i, s} -> IO.iodata_to_binary(s) end)

  test "the template is not empty" do
    assert length(pot().messages) > 100
  end

  for locale <- @locales do
    describe "#{locale}" do
      test "has exactly the template's entries, none obsolete" do
        po = po(unquote(locale))
        refute Enum.any?(po.messages, & &1.obsolete)

        assert Enum.sort(Enum.map(po.messages, &key/1)) ==
                 Enum.sort(Enum.map(pot().messages, &key/1))
      end

      test "declares the right number of plural forms" do
        header = po(unquote(locale)).headers |> Enum.join("\n")
        [_, n] = Regex.run(~r/nplurals=(\d+)/, header)
        assert String.to_integer(n) == Map.fetch!(@plural_forms, unquote(locale))
        assert header =~ "Language: #{unquote(locale)}"
      end

      test "has no fuzzy entry" do
        fuzzy =
          for m <- po(unquote(locale)).messages, "fuzzy" in List.flatten(m.flags), do: key(m)

        assert fuzzy == []
      end
    end
  end

  for locale <- @translated do
    describe "#{locale} translations" do
      test "every entry is translated, in every plural form" do
        nplurals = Map.fetch!(@plural_forms, unquote(locale))

        problems =
          for m <- po(unquote(locale)).messages,
              not match?(%{msgid: [""]}, m),
              forms = forms(m),
              Enum.any?(forms, &(String.trim(&1) == "")) or
                (match?(%Message.Plural{}, m) and length(forms) != nplurals),
              do: key(m)

        assert problems == []
      end

      test "keeps every %{placeholder} of the English text, and only those" do
        problems =
          for m <- po(unquote(locale)).messages,
              not match?(%{msgid: [""]}, m),
              {form, english} <- english_per_form(m),
              placeholders(form) != placeholders(english),
              do: {key(m), form}

        assert problems == []
      end

      test "resolves through the backend" do
        for m <- po(unquote(locale)).messages, not match?(%{msgid: [""]}, m) do
          ctxt = m.msgctxt && IO.iodata_to_binary(m.msgctxt)
          id = IO.iodata_to_binary(m.msgid)

          result =
            case m do
              %Message.Plural{msgid_plural: plural} ->
                @backend.lngettext(
                  unquote(locale),
                  "default",
                  ctxt,
                  id,
                  IO.iodata_to_binary(plural),
                  5,
                  %{
                    count: 5
                  }
                )

              %Message.Singular{} ->
                @backend.lgettext(unquote(locale), "default", ctxt, id, %{})
            end

          # `{:default, _}` is no translation: an empty or a fuzzy msgstr.
          refute match?({:default, _}, result), "#{unquote(locale)}: #{inspect(id)}"
        end
      end
    end
  end

  # Each translated form against the English text it stands for (a plural's
  # forms all keep the placeholders of the plural msgid).
  defp english_per_form(%Message.Singular{msgid: id} = m),
    do: Enum.map(forms(m), &{&1, IO.iodata_to_binary(id)})

  defp english_per_form(%Message.Plural{msgid_plural: plural} = m),
    do: Enum.map(forms(m), &{&1, IO.iodata_to_binary(plural)})

  test "the package ships its catalogue" do
    assert "priv" in Mix.Project.config()[:package][:files]
  end
end
