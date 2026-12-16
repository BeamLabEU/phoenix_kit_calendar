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
          {"fr", "Calendrier"}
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

      assert Gettext.dgettext(@backend, "default", "Invite staff") == "Приглашать сотрудников"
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

      # every string is a msgid the catalogue translates
      for w <- widgets, text <- [w.name, w.description, w.category] do
        assert Gettext.dgettext(@backend, "default", text) != "" and is_binary(text)
      end

      assert Gettext.dgettext(@backend, "default", "Upcoming events") == "Предстоящие события"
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

    test "narrow weekday letters are the first letter of the short names" do
      Gettext.put_locale("en")
      narrow = Texts.calendar_translations().day_names_narrow
      assert Enum.map(1..7, &narrow[&1]) == ~w(M T W T F S S)

      Gettext.put_locale("fr")
      narrow = Texts.calendar_translations().day_names_narrow
      assert Enum.map(1..7, &narrow[&1]) == ~w(L M M J V S D)

      Gettext.put_locale("uk")
      narrow = Texts.calendar_translations().day_names_narrow
      assert Enum.map(1..7, &narrow[&1]) == ~w(П В С Ч П С Н)
    end

    test "a short date puts the day where the language does" do
      date = ~D[2026-12-16]

      for {locale, expected} <- [
            {"en", "Dec 16"},
            {"et", "16. dets"},
            {"ru", "16 дек."},
            {"uk", "16 груд."},
            {"de", "16. Dez."},
            {"fr", "16 déc."}
          ] do
        Gettext.put_locale(locale)
        assert Texts.short_date(date) == expected, locale
      end
    end

    test "the weekday of a date" do
      Gettext.put_locale("et")
      assert Texts.weekday_name(~D[2026-12-16]) == "Kolmapäev"
    end

    test "every entry has a value for every month and weekday in every language" do
      for locale <- ~w(en et ru uk de fr) do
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
