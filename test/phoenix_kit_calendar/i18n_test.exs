defmodule PhoenixKitCalendar.I18nTest do
  @moduledoc """
  The module's own backend is wired in: the tab and the permission labels are
  msgids that core resolves through it, the catalogue data stays raw, and the
  month and weekday names follow the process locale.

  The process-wide locale is process-local, so these tests need no database
  and may run beside the others.
  """
  use ExUnit.Case, async: true

  alias PhoenixKit.Dashboard.Tab
  alias PhoenixKitCalendar.Schemas.Event
  alias PhoenixKitCalendar.Web.Texts

  @backend PhoenixKitCalendar.Gettext

  # {locale, msgid} whose translation is the English word itself.
  @same_word [{"fr", "Compact"}]

  describe "the admin tab" do
    test "names the module's backend" do
      assert [%Tab{id: :admin_calendar, gettext_backend: @backend, label: "Calendar"} = tab] =
               PhoenixKitCalendar.admin_tabs()

      assert tab.gettext_domain in [nil, "default"]
    end

    for {locale, label} <- [
          {"et", "Kalender"},
          {"ru", "Календарь"},
          {"uk", "Календар"},
          {"de", "Kalender"},
          {"fr", "Calendrier"},
          {"es", "Calendario"},
          {"it", "Calendario"},
          {"pl", "Kalendarz"},
          {"zh", "日历"}
        ] do
      test "label resolves to #{label} in #{locale}" do
        Gettext.put_locale(unquote(locale))
        [tab] = PhoenixKitCalendar.admin_tabs()
        assert Tab.localized_label(tab) == unquote(label)
      end
    end

    test "an unknown locale falls back to the msgid" do
      Gettext.put_locale("zz")
      [tab] = PhoenixKitCalendar.admin_tabs()
      assert Tab.localized_label(tab) == "Calendar"
    end
  end

  describe "permission metadata" do
    test "names the backend and holds raw msgids that translate through it" do
      meta = PhoenixKitCalendar.permission_metadata()
      assert meta.gettext_backend == @backend
      assert meta.label == "Calendar"

      Gettext.put_locale("ru")

      for text <- [
            meta.description | Enum.flat_map(meta.sub_permissions, &[&1.label, &1.description])
          ] do
        refute Gettext.dgettext(@backend, "default", text) == text, "no translation: #{text}"
      end

      assert Gettext.dgettext(@backend, "default", "Invite staff") == "Приглашение сотрудников"
    end

    test "is not translated at build time" do
      Gettext.put_locale("ru")
      assert PhoenixKitCalendar.permission_metadata().label == "Calendar"

      assert PhoenixKitCalendar.permission_metadata().sub_permissions
             |> hd()
             |> Map.fetch!(:label) ==
               "View other users' calendars"
    end
  end

  describe "widget catalogue" do
    test "stays raw English data (the dashboards registry memoizes it)" do
      Gettext.put_locale("ru")
      widgets = PhoenixKitCalendar.phoenix_kit_widgets()

      assert Enum.map(widgets, & &1.name) == ["Upcoming events", "Today's agenda", "Mini month"]

      labels = for w <- widgets, f <- w.settings_schema, do: f.label
      assert labels == ["Events to show", "Show location", "Show location"]
    end

    test "every string of it is a msgid the catalogue translates, view names included" do
      widgets = PhoenixKitCalendar.phoenix_kit_widgets()

      texts =
        for w <- widgets,
            text <-
              [w.name, w.description, w.category] ++
                Enum.map(Map.get(w, :views, []), & &1.name) ++
                Enum.map(w.settings_schema, & &1.label),
            uniq: true,
            do: text

      assert "Detailed" in texts and "Compact" in texts

      for locale <- ~w(et ru uk de fr es it pl zh), text <- texts do
        Gettext.put_locale(locale)
        translated = Gettext.dgettext(@backend, "default", text)
        # a word that is the same in both languages ("Compact" in French)
        unless {locale, text} in @same_word do
          refute translated == text, "#{locale}: no translation for #{inspect(text)}"
        end
      end
    end

    test "a known msgid reads in the locale" do
      Gettext.put_locale("ru")
      assert Gettext.dgettext(@backend, "default", "Upcoming events") == "Предстоящие события"
      assert Gettext.dgettext(@backend, "default", "Mini month") == "Мини-календарь"
    end
  end

  describe "Texts" do
    test "month and weekday names follow the locale" do
      Gettext.put_locale("ru")
      t = Texts.calendar_translations()
      assert t.month_names[12] == "Декабрь"
      assert t.day_names[1] == "Понедельник"
      assert t.day_names_short[7] == "Вс"
      assert t.labels.today == "Сегодня"
      # the component fills the number in itself
      assert t.labels.more == "+%{count} ещё"

      Gettext.put_locale("en")
      assert Texts.calendar_translations().month_names[5] == "May"
      assert Texts.calendar_translations().day_names_short[3] == "Wed"
    end

    test "narrow weekday letters are their own entries per day" do
      Gettext.put_locale("en")
      narrow = Texts.calendar_translations().day_names_narrow
      assert Enum.map(1..7, &narrow[&1]) == ~w(M T W T F S S)

      Gettext.put_locale("fr")
      narrow = Texts.calendar_translations().day_names_narrow
      assert Enum.map(1..7, &narrow[&1]) == ~w(L M M J V S D)

      Gettext.put_locale("uk")
      narrow = Texts.calendar_translations().day_names_narrow
      assert Enum.map(1..7, &narrow[&1]) == ~w(П В С Ч П С Н)

      Gettext.put_locale("ru")
      narrow = Texts.calendar_translations().day_names_narrow
      assert Enum.map(1..7, &narrow[&1]) == ~w(П В С Ч П С В)
    end

    test "a short date puts the day where the language does" do
      date = ~D[2026-12-16]

      for {locale, expected} <- [
            {"en", "Dec 16"},
            {"et", "16. dets"},
            {"ru", "16 дек."},
            {"uk", "16 груд."},
            {"de", "16. Dez."},
            {"fr", "16 déc."},
            {"es", "16 dic"},
            {"it", "16 dic"},
            {"pl", "16 gru"},
            {"zh", "12月16日"}
          ] do
        Gettext.put_locale(locale)
        assert Texts.short_date(date) == expected, locale
      end
    end

    # The mini month prints `{month_names_short} {year}` (stand-alone, first
    # letter capitalised in every language); a date prints the month after the
    # day number, in the form the language writes there (ru: "16 мая" but the
    # header "Май", "16 мар." but "Март").
    @header %{
      "ru" => ~w(Янв. Февр. Март Апр. Май Июнь Июль Авг. Сент. Окт. Нояб. Дек.),
      "uk" => ~w(Січ. Лют. Бер. Квіт. Трав. Черв. Лип. Серп. Вер. Жовт. Лист. Груд.),
      "pl" => ~w(Sty Lut Mar Kwi Maj Cze Lip Sie Wrz Paź Lis Gru)
    }
    @in_date %{
      "ru" => ~w(янв. февр. мар. апр. мая июн. июл. авг. сент. окт. нояб. дек.),
      "uk" => ~w(січ. лют. бер. квіт. трав. черв. лип. серп. вер. жовт. лист. груд.),
      "pl" => ~w(sty lut mar kwi maj cze lip sie wrz paź lis gru)
    }

    for locale <- ~w(ru uk pl) do
      test "all 12 months in #{locale}: the stand-alone header form and the form in a date" do
        Gettext.put_locale(unquote(locale))
        header = Texts.calendar_translations().month_names_short

        assert Enum.map(1..12, &header[&1]) == Map.fetch!(@header, unquote(locale))

        dates = for m <- 1..12, do: Texts.short_date(Date.new!(2026, m, 16))

        expected =
          for name <- Map.fetch!(@in_date, unquote(locale)), do: day_first(unquote(locale), name)

        assert dates == expected
      end
    end

    # ru/uk/pl write the day first, no dot after it.
    defp day_first(_locale, name), do: "16 " <> name

    test "every header starts with a capital in every language, a date month is never empty" do
      for locale <- ~w(en et ru uk de fr es it pl zh) do
        Gettext.put_locale(locale)
        header = Texts.calendar_translations().month_names_short

        for m <- 1..12 do
          first = header[m] |> String.first()
          assert first == String.upcase(first), "#{locale} header #{m}: #{header[m]}"
          assert String.trim(Texts.short_date(Date.new!(2026, m, 5))) != ""
        end
      end
    end

    # The mini month's heading is a pattern of its own, so a language can order
    # month and year its way (zh: 2026年12月).
    test "the month-and-year heading, for all 12 months" do
      expected = %{
        "en" => ~w(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec),
        "ru" => @header["ru"],
        "uk" => @header["uk"],
        "pl" => @header["pl"],
        "fr" => ~w(Janv. Févr. Mars Avr. Mai Juin Juil. Août Sept. Oct. Nov. Déc.)
      }

      for {locale, names} <- expected do
        Gettext.put_locale(locale)

        assert Enum.map(1..12, &Texts.month_heading(Date.new!(2026, &1, 1))) ==
                 Enum.map(names, &"#{&1} 2026"),
               locale
      end

      Gettext.put_locale("zh")

      assert Enum.map(1..12, &Texts.month_heading(Date.new!(2026, &1, 1))) ==
               Enum.map(1..12, &"2026年#{&1}月")
    end

    test "zh full month names read like the short ones, so the grid title is consistent" do
      Gettext.put_locale("zh")
      t = Texts.calendar_translations()
      assert Enum.map(1..12, &t.month_names[&1]) == Enum.map(1..12, &"#{&1}月")
      assert Enum.map(1..12, &t.month_names_short[&1]) == Enum.map(1..12, &"#{&1}月")
    end

    test "a date and a time are joined the language's way" do
      for {locale, expected} <- [
            {"en", "Dec 16, 09:00"},
            {"ru", "16 дек., 09:00"},
            {"zh", "12月16日 09:00"}
          ] do
        Gettext.put_locale(locale)
        assert Texts.date_time(Texts.short_date(~D[2026-12-16]), "09:00") == expected, locale
      end
    end

    test "the weekday of a date" do
      Gettext.put_locale("et")
      assert Texts.weekday_name(~D[2026-12-16]) == "Kolmapäev"
    end

    test "every entry has a value for every month and weekday in every language" do
      for locale <- ~w(en et ru uk de fr es it pl zh) do
        Gettext.put_locale(locale)
        t = Texts.calendar_translations()

        for key <- [:day_names, :day_names_short, :day_names_narrow],
            n <- 1..7,
            do: assert(String.trim(t[key][n]) != "", "#{locale} #{key} #{n}")

        for key <- [:month_names, :month_names_short],
            n <- 1..12,
            do: assert(String.trim(t[key][n]) != "", "#{locale} #{key} #{n}")
      end
    end
  end

  describe "changeset messages" do
    test "are worded in the process locale" do
      attrs = %{"title" => "x", "all_day" => "true"}
      Gettext.put_locale("ru")

      changeset =
        Event.changeset(%Event{}, attrs)

      assert {"обязательно для событий на весь день", _} = changeset.errors[:starts_on]

      Gettext.put_locale("en")

      changeset =
        Event.changeset(%Event{}, attrs)

      assert {"is required for all-day events", _} = changeset.errors[:starts_on]
    end
  end
end
