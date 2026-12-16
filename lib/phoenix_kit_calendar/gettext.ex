defmodule PhoenixKitCalendar.Gettext do
  @moduledoc """
  Gettext backend of the calendar module: its admin page, widgets, permission
  labels and validation messages.

  The catalogues live under `priv/gettext/` (`default.pot` plus one
  `<locale>/LC_MESSAGES/default.po` per language). The locale is set per
  request by the host application; this module only owns the lookups.
  """
  # One compiled module per locale and domain, so the catalogues compile in
  # parallel instead of one long serial compile. Lookups are unchanged.
  use Gettext.Backend,
    otp_app: :phoenix_kit_calendar,
    split_module_by: [:locale, :domain]
end
