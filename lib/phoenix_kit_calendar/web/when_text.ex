defmodule PhoenixKitCalendar.Web.WhenText do
  @moduledoc """
  When an event is, as the viewer reads it: in their timezone, in the site's
  `date_format` / `time_format` (or the viewer's country format), through
  core's `PhoenixKit.Utils.Date`. Shared by the event modal and the widgets, so
  the two write a time the same way.

  `viewer` is the page's or the widget's scope (or `nil`: the site's zone and
  formats).
  """

  alias PhoenixKit.Settings
  alias PhoenixKit.Users.Auth.Scope
  alias PhoenixKit.Utils.Date, as: DateUtils

  @doc "The time of day of an instant (`14:05`, `02:05 PM`)."
  @spec time(DateTime.t(), Scope.t() | nil) :: String.t()
  def time(%DateTime{} = at, viewer), do: DateUtils.for_viewer(at, viewer, as: :time)

  @doc """
  From one instant to another. The end is a bare time only when it falls on the
  day of the start; on any other day it carries its date (`2026-12-16 22:00 –
  2026-12-17 09:00`). Without an end, the start alone.
  """
  @spec period(DateTime.t(), DateTime.t() | nil, Scope.t() | nil) :: String.t()
  def period(%DateTime{} = starts_at, nil, viewer), do: DateUtils.for_viewer(starts_at, viewer)

  def period(%DateTime{} = starts_at, %DateTime{} = ends_at, viewer) do
    same_day? = date(starts_at, viewer) == date(ends_at, viewer)
    ends = if same_day?, do: time(ends_at, viewer), else: DateUtils.for_viewer(ends_at, viewer)

    "#{DateUtils.for_viewer(starts_at, viewer)} – #{ends}"
  end

  @doc """
  Whole days, from the first to the EXCLUSIVE end (the stored form), written
  with the last day itself. Dates are not instants: no timezone applies.
  """
  @spec days(Date.t(), Date.t(), Scope.t() | nil) :: String.t()
  def days(%Date{} = first, %Date{} = exclusive_end, viewer) do
    last = Date.add(exclusive_end, -1)
    format = date_format(viewer)

    if Date.compare(last, first) == :gt,
      do: "#{DateUtils.format_date(first, format)} – #{DateUtils.format_date(last, format)}",
      else: DateUtils.format_date(first, format)
  end

  defp date(at, viewer), do: DateUtils.for_viewer(at, viewer, as: :date)

  # `for_viewer/3` takes instants only; for a plain date, the format it picks.
  defp date_format(viewer) do
    setting = Settings.get_setting_cached("date_format", "Y-m-d")

    case viewer do
      %Scope{user: user} -> DateUtils.user_date_format(user, setting)
      _ -> DateUtils.viewer_date_format(setting)
    end
  end
end
