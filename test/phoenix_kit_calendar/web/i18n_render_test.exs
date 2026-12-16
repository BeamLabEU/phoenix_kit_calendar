defmodule PhoenixKitCalendar.Web.I18nRenderTest do
  @moduledoc """
  The page and the widgets render in the viewer's language through the module's
  own backend: Russian on the admin page (the locale reaches the LiveView
  process through the session, as the host's locale plug does in production),
  Estonian in the widgets.
  """
  use PhoenixKitCalendar.LiveCase, async: false

  import Ecto.Query, only: [from: 2]

  alias PhoenixKit.Users.Auth
  alias PhoenixKitCalendar.Events
  alias PhoenixKitCalendar.Test.Repo
  alias PhoenixKitCalendar.Web.MiniMonthWidget
  alias PhoenixKitCalendar.Web.TodayAgendaWidget
  alias PhoenixKitCalendar.Web.UpcomingWidget

  setup do
    {:ok, _} = PhoenixKitCalendar.enable_system()

    {:ok, me} =
      Auth.register_user(%{
        email: "i18n_#{System.unique_integer([:positive])}@example.com",
        password: "ValidPassword123!"
      })

    %{me: me}
  end

  defp scope(user, perms \\ ["calendar"]),
    do: fake_scope(user_uuid: user.uuid, permissions: perms)

  defp page(conn, user, locale, perms \\ ["calendar"]) do
    conn
    |> put_test_scope(scope(user, perms))
    |> put_test_locale(locale)
    |> live("/en/admin/calendar")
  end

  defp seed_location(name) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    {:ok, uuid_bin} = Ecto.UUID.dump(Ecto.UUID.generate())

    {1, _} =
      Repo.insert_all("phoenix_kit_locations", [
        %{uuid: uuid_bin, name: name, inserted_at: now, updated_at: now}
      ])

    :ok
  end

  describe "the admin page" do
    test "renders in Russian: heading, buttons, month and weekdays", %{conn: conn, me: me} do
      {:ok, _view, html} = page(conn, me, "ru")

      assert html =~ "Мой календарь"
      assert html =~ "Новое событие"
      # month name + year in the grid header, weekday abbreviations
      assert html =~
               ~r/(Январь|Февраль|Март|Апрель|Май|Июнь|Июль|Август|Сентябрь|Октябрь|Ноябрь|Декабрь)\s+\d{4}/

      assert html =~ "Пн"
      # today is on screen, so the grid offers "go to today" only as its label
      assert html =~ "Перейти к сегодняшнему дню"
      assert html =~ "Следующий месяц"
      refute html =~ "New event"
    end

    test "renders in Estonian, with the people panel for view_others holders",
         %{conn: conn, me: me} do
      {:ok, _view, html} = page(conn, me, "et", ["calendar", "calendar.view_others"])

      assert html =~ "Minu kalender"
      assert html =~ "Uus sündmus"
      assert html =~ "Kalendrid"
      assert html =~ "Otsi inimesi…"
      refute html =~ "Search people"
    end

    test "renders in the languages core ships beyond the module's first six", %{
      conn: conn,
      me: me
    } do
      for {locale, heading, new_event} <- [
            {"es", "Mi calendario", "Nuevo evento"},
            {"it", "Il mio calendario", "Nuovo evento"},
            {"pl", "Mój kalendarz", "Nowe wydarzenie"},
            {"zh", "我的日历", "新建事件"}
          ] do
        {:ok, _view, html} = page(conn, me, locale)
        assert html =~ heading, locale
        assert html =~ new_event, locale
        refute html =~ "New event", locale
      end
    end

    test "both pickers carry the translated empty-result text", %{conn: conn, me: me} do
      # the locations module on and one stored location: both pickers render
      {:ok, _} = PhoenixKitLocations.enable_system()
      seed_location("Переговорная 4")

      {:ok, view, _html} = page(conn, me, "ru", ["calendar", "calendar.invite_platform_users"])

      view |> element("button", "Новое событие") |> render_click()
      html = render(view)

      assert html =~ "calendar-location-picker"
      assert html =~ "calendar-participant-search"
      assert length(Regex.scan(~r/data-t-no-matches="Совпадений нет"/, html)) == 2
      refute html =~ ~s(data-t-no-matches="No matches")
    end

    test "the event form and its flashes are translated", %{conn: conn, me: me} do
      {:ok, view, _html} = page(conn, me, "ru")

      view |> element("button", "Новое событие") |> render_click()
      html = render(view)
      assert html =~ "Название"
      assert html =~ "Весь день"
      assert html =~ "Начало"
      assert html =~ "Участники"
      assert html =~ "Сохранить"
      assert html =~ "Синий"

      # an end before the start: the changeset's own message, in Russian
      html =
        view
        |> form("#calendar-event-form", %{
          "event" => %{
            "title" => "Планёрка",
            "starts_at" => "2026-12-20T10:00",
            "ends_at" => "2026-12-20T09:00"
          }
        })
        |> render_submit()

      assert html =~ "должно быть позже начала"

      html =
        view
        |> form("#calendar-event-form", %{
          "event" => %{"starts_at" => "2026-12-20T10:00", "ends_at" => "2026-12-20T11:00"}
        })
        |> render_submit()

      assert html =~ "Событие сохранено"
      refute html =~ "Event saved"
    end

    # The notice is a whole sentence per frame (not one with a swapped noun),
    # and it follows the toggle: the template names the assigns it reads.
    for {locale, viewer_frame, owner_frame} <- [
          {"en", "Times are shown in your timezone.", "Times are shown in their timezone."},
          {"ru", "Время показано по вашему часовому поясу.",
           "Время показано по часовому поясу владельца календаря."}
        ] do
      test "the timezone notice names the frame the times are in (#{locale})", %{
        conn: conn,
        me: me
      } do
        {:ok, other} =
          Auth.register_user(%{
            email: "i18n_tz_#{System.unique_integer([:positive])}@example.com",
            password: "ValidPassword123!"
          })

        {:ok, other_bin} = Ecto.UUID.dump(other.uuid)

        Repo.update_all(
          from(u in "phoenix_kit_users", where: u.uuid == ^other_bin),
          set: [user_timezone: "America/New_York"]
        )

        {:ok, event} =
          Events.create_event(scope(other), other.uuid, %{
            "title" => "Their standup",
            "starts_at" => DateTime.new!(Date.utc_today(), ~T[12:00:00], "Etc/UTC"),
            "ends_at" => DateTime.new!(Date.utc_today(), ~T[13:00:00], "Etc/UTC")
          })

        {:ok, view, _html} =
          conn
          |> put_test_scope(
            fake_scope(
              user_uuid: me.uuid,
              permissions: ["calendar", "calendar.view_others", "calendar.edit_others"],
              user_timezone: "Europe/Tallinn"
            )
          )
          |> put_test_locale(unquote(locale))
          |> live("/en/admin/calendar")

        send(view.pid, {:calendar_event_click, event.uuid})
        html = render(view)

        # times open in the VIEWER's frame
        assert html =~ unquote(viewer_frame)
        refute html =~ unquote(owner_frame)

        html =
          view
          |> form("#calendar-event-form", %{"owner_tz_entry" => "true"})
          |> render_change()

        assert html =~ unquote(owner_frame)
        refute html =~ unquote(viewer_frame)
      end
    end

    test "stays English in English", %{conn: conn, me: me} do
      {:ok, _view, html} = page(conn, me, "en")
      assert html =~ "My calendar"
      assert html =~ "New event"
    end
  end

  describe "the widgets" do
    defp widget_scope(user), do: scope(user)

    test "render in Estonian", %{me: me} do
      Gettext.put_locale("et")
      s = widget_scope(me)

      empty =
        render_component(UpcomingWidget, id: "u", scope: s, settings: %{}, size: %{w: 12, h: 8})

      assert empty =~ "Tulevasi sündmusi pole"

      today =
        render_component(TodayAgendaWidget,
          id: "t",
          scope: s,
          settings: %{},
          size: %{w: 12, h: 8}
        )

      assert today =~ "Täna pole midagi planeeritud"
      # weekday name + short date in Estonian order ("16. dets")
      assert today =~ ~r/(Esmaspäev|Teisipäev|Kolmapäev|Neljapäev|Reede|Laupäev|Pühapäev)/
      assert today =~ ~r/\d{1,2}\. [a-zä]+/u
    end

    test "list dates and the all-day label are translated", %{me: me} do
      Gettext.put_locale("ru")
      s = widget_scope(me)
      today = Date.utc_today()

      {:ok, _} =
        Events.create_event(s, me.uuid, %{
          "title" => "Выезд",
          "all_day" => "true",
          "starts_on" => today,
          "ends_on" => Date.add(today, 1)
        })

      html =
        render_component(TodayAgendaWidget,
          id: "t",
          scope: s,
          settings: %{},
          size: %{w: 12, h: 8}
        )

      assert html =~ "Выезд"
      assert html =~ "Весь день"
      refute html =~ "All day"
    end

    test "the mini month's header uses the translated month", %{me: me} do
      Gettext.put_locale("fr")

      html =
        render_component(MiniMonthWidget,
          id: "m",
          scope: widget_scope(me),
          settings: %{},
          size: %{w: 12, h: 12}
        )

      # this month's heading, exactly (a table kept apart from the catalogue)
      fr = ~w(Janv. Févr. Mars Avr. Mai Juin Juil. Août Sept. Oct. Nov. Déc.)
      today = Date.utc_today()

      assert html =~ "#{Enum.at(fr, today.month - 1)} #{today.year}"
    end

    test "the mini month's heading puts the year first in Chinese", %{me: me} do
      Gettext.put_locale("zh")

      html =
        render_component(MiniMonthWidget,
          id: "m",
          scope: widget_scope(me),
          settings: %{},
          size: %{w: 12, h: 12}
        )

      today = Date.utc_today()
      assert html =~ "#{today.year}年#{today.month}月"
    end
  end
end
