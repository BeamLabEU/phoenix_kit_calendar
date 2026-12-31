defmodule PhoenixKitCalendar.Web.WhenTextTest do
  @moduledoc """
  An event's times as the viewer reads them: their timezone, the site's date
  and time formats, and an end that names its day when it is not the start's.
  """
  use PhoenixKitCalendar.DataCase, async: false

  alias PhoenixKit.Settings
  alias PhoenixKit.Users.Auth.Scope
  alias PhoenixKit.Users.Auth.User
  alias PhoenixKitCalendar.Web.WhenText

  @moduletag :integration

  defp viewer(tz), do: %Scope{user: %User{user_timezone: tz}, authenticated?: true}

  test "an end on the start's day is a bare time" do
    assert WhenText.period(~U[2026-12-16 09:00:00Z], ~U[2026-12-16 10:30:00Z], viewer("Etc/UTC")) ==
             "2026-12-16 09:00 – 10:30"
  end

  test "an end on a later day carries its date" do
    assert WhenText.period(~U[2026-12-16 22:00:00Z], ~U[2026-12-17 09:00:00Z], viewer("Etc/UTC")) ==
             "2026-12-16 22:00 – 2026-12-17 09:00"
  end

  test "which day it is, is the viewer's: summer and winter offsets of each hemisphere" do
    starts_at = ~U[2026-07-16 20:00:00Z]
    ends_at = ~U[2026-07-16 22:00:00Z]

    # +3 in July (+2 in winter): local midnight falls between the two.
    assert WhenText.period(starts_at, ends_at, viewer("Europe/Tallinn")) ==
             "2026-07-16 23:00 – 2026-07-17 01:00"

    # +10 in July (+11 in January): both are the next morning.
    assert WhenText.period(starts_at, ends_at, viewer("Australia/Sydney")) ==
             "2026-07-17 06:00 – 08:00"
  end

  test "without an end, the start alone" do
    assert WhenText.period(~U[2026-12-16 09:00:00Z], nil, viewer("Etc/UTC")) == "2026-12-16 09:00"
  end

  test "whole days: the exclusive end is written as the last day, no zone applies" do
    for tz <- ["America/New_York", "Australia/Sydney"] do
      assert WhenText.days(~D[2026-12-16], ~D[2026-12-17], viewer(tz)) == "2026-12-16"

      assert WhenText.days(~D[2026-12-16], ~D[2026-12-19], viewer(tz)) ==
               "2026-12-16 – 2026-12-18"
    end
  end

  test "the site's date and time formats are used" do
    {:ok, _} = Settings.update_setting("date_format", "d.m.Y")
    {:ok, _} = Settings.update_setting("time_format", "h:i A")
    viewer = viewer("Etc/UTC")

    assert WhenText.time(~U[2026-12-16 14:05:00Z], viewer) == "02:05 PM"

    assert WhenText.period(~U[2026-12-16 14:00:00Z], ~U[2026-12-17 09:00:00Z], viewer) ==
             "16.12.2026 02:00 PM – 17.12.2026 09:00 AM"

    assert WhenText.days(~D[2026-12-16], ~D[2026-12-18], viewer) == "16.12.2026 – 17.12.2026"
  end

  test "no viewer reads the site's zone" do
    {:ok, _} = Settings.update_setting("time_zone", "Europe/Tallinn")
    assert WhenText.time(~U[2026-07-16 09:00:00Z], nil) == "12:00"
  end
end
