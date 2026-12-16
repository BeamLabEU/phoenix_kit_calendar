defmodule PhoenixKitCalendar.Web.Texts do
  @moduledoc """
  Names of months and weekdays, the labels of the calendar component, and short
  dates, in the viewer's language.

  `phoenix_live_calendar` draws the month grid with English names unless it is
  handed a `translations` map (`PhoenixLiveCalendar.Utils.I18n`);
  `calendar_translations/0` builds that map from this module's catalogue, and
  the widgets use the same names for their own dates, so the page and the
  widgets agree. Every function answers in the process locale, so call it from
  the process that renders (a mount or a render), never from a cache.
  """

  use Gettext, backend: PhoenixKitCalendar.Gettext

  @doc """
  The `translations` map for `PhoenixLiveCalendar.CalendarComponent` and
  `PhoenixLiveCalendar.Components.MiniCalendar`.

  `month_names_short` is the STAND-ALONE short form, which the mini month
  prints as its header (`Dec 2026`, `Дек. 2026`), first letter capitalised in
  every language. A short month after a day number is another form in some
  languages (`16 дек.`, `16 мая`), kept apart for `short_date/1`.
  """
  @spec calendar_translations() :: map()
  def calendar_translations do
    %{
      day_names: day_names(),
      day_names_short: day_names_short(),
      day_names_narrow: day_names_narrow(),
      month_names: month_names(),
      month_names_short: month_names_short(),
      labels: labels()
    }
  end

  @doc "The full weekday name of a date."
  @spec weekday_name(Date.t()) :: String.t()
  def weekday_name(%Date{} = date), do: Map.fetch!(day_names(), Date.day_of_week(date))

  @doc """
  A date as month and day (`Dec 16`; `16 дек.` where the language puts the day
  first), with the month in its form after a day number.
  """
  @spec short_date(Date.t()) :: String.t()
  def short_date(%Date{} = date) do
    pgettext("short date: month and day", "%{month} %{day}",
      month: Map.fetch!(date_month_names(), date.month),
      day: date.day
    )
  end

  @doc "A date and a time of day joined (`Dec 16, 09:00`; zh writes them with a space)."
  @spec date_time(String.t(), String.t()) :: String.t()
  def date_time(date, time),
    do: pgettext("date and time", "%{date}, %{time}", date: date, time: time)

  @doc """
  The month-and-year heading of a mini month (`Dec 2026`, `2026年12月`), the
  month in its stand-alone short form.
  """
  @spec month_heading(Date.t()) :: String.t()
  def month_heading(%Date{} = date) do
    pgettext("month and year heading", "%{month} %{year}",
      month: Map.fetch!(month_names_short(), date.month),
      year: date.year
    )
  end

  @doc "The short month names as they read after a day number, by month number."
  @spec date_month_names() :: %{(1..12) => String.t()}
  def date_month_names do
    %{
      1 => pgettext("month name in a date, short", "Jan"),
      2 => pgettext("month name in a date, short", "Feb"),
      3 => pgettext("month name in a date, short", "Mar"),
      4 => pgettext("month name in a date, short", "Apr"),
      5 => pgettext("month name in a date, short", "May"),
      6 => pgettext("month name in a date, short", "Jun"),
      7 => pgettext("month name in a date, short", "Jul"),
      8 => pgettext("month name in a date, short", "Aug"),
      9 => pgettext("month name in a date, short", "Sep"),
      10 => pgettext("month name in a date, short", "Oct"),
      11 => pgettext("month name in a date, short", "Nov"),
      12 => pgettext("month name in a date, short", "Dec")
    }
  end

  # One msgctxt per day: "T" and "S" each stand for two days, and a language's
  # letters for them differ (ru: В/Ч, С/В).
  defp day_names_narrow do
    %{
      1 => pgettext("weekday name, narrow: Monday", "M"),
      2 => pgettext("weekday name, narrow: Tuesday", "T"),
      3 => pgettext("weekday name, narrow: Wednesday", "W"),
      4 => pgettext("weekday name, narrow: Thursday", "T"),
      5 => pgettext("weekday name, narrow: Friday", "F"),
      6 => pgettext("weekday name, narrow: Saturday", "S"),
      7 => pgettext("weekday name, narrow: Sunday", "S")
    }
  end

  defp day_names do
    %{
      1 => pgettext("weekday name", "Monday"),
      2 => pgettext("weekday name", "Tuesday"),
      3 => pgettext("weekday name", "Wednesday"),
      4 => pgettext("weekday name", "Thursday"),
      5 => pgettext("weekday name", "Friday"),
      6 => pgettext("weekday name", "Saturday"),
      7 => pgettext("weekday name", "Sunday")
    }
  end

  defp day_names_short do
    %{
      1 => pgettext("weekday name, short", "Mon"),
      2 => pgettext("weekday name, short", "Tue"),
      3 => pgettext("weekday name, short", "Wed"),
      4 => pgettext("weekday name, short", "Thu"),
      5 => pgettext("weekday name, short", "Fri"),
      6 => pgettext("weekday name, short", "Sat"),
      7 => pgettext("weekday name, short", "Sun")
    }
  end

  defp month_names do
    %{
      1 => pgettext("month name", "January"),
      2 => pgettext("month name", "February"),
      3 => pgettext("month name", "March"),
      4 => pgettext("month name", "April"),
      5 => pgettext("month name", "May"),
      6 => pgettext("month name", "June"),
      7 => pgettext("month name", "July"),
      8 => pgettext("month name", "August"),
      9 => pgettext("month name", "September"),
      10 => pgettext("month name", "October"),
      11 => pgettext("month name", "November"),
      12 => pgettext("month name", "December")
    }
  end

  defp month_names_short do
    %{
      1 => pgettext("month name, short", "Jan"),
      2 => pgettext("month name, short", "Feb"),
      3 => pgettext("month name, short", "Mar"),
      4 => pgettext("month name, short", "Apr"),
      5 => pgettext("month name, short", "May"),
      6 => pgettext("month name, short", "Jun"),
      7 => pgettext("month name, short", "Jul"),
      8 => pgettext("month name, short", "Aug"),
      9 => pgettext("month name, short", "Sep"),
      10 => pgettext("month name, short", "Oct"),
      11 => pgettext("month name, short", "Nov"),
      12 => pgettext("month name, short", "Dec")
    }
  end

  # The labels the month view draws. "+%{count} more" keeps its placeholder:
  # the component fills the number in itself.
  defp labels do
    %{
      today: gettext("Today"),
      month: gettext("Month"),
      more: gettext("+%{count} more", count: "%{count}"),
      no_events: gettext("No events"),
      all_day: gettext("All day"),
      prev: gettext("Previous"),
      next: gettext("Next"),
      prev_month: gettext("Previous month"),
      next_month: gettext("Next month"),
      go_to_today: gettext("Go to today"),
      layers: gettext("Calendars"),
      ongoing: gettext("Ongoing")
    }
  end
end
