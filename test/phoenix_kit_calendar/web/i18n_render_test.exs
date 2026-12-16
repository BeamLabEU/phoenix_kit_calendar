defmodule PhoenixKitCalendar.Web.I18nRenderTest do
  @moduledoc """
  The page and the widgets render in the viewer's language through the module's
  own backend: Russian on the admin page (the locale reaches the LiveView
  process through the session, as the host's locale plug does in production),
  Estonian in the widgets.
  """
  use PhoenixKitCalendar.LiveCase, async: false

  alias PhoenixKit.Users.Auth
  alias PhoenixKitCalendar.Events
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

      assert html =~
               ~r/(janv\.|févr\.|mars|avr\.|mai|juin|juil\.|août|sept\.|oct\.|nov\.|déc\.)\s+\d{4}/
    end
  end
end
