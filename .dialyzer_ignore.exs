# Dialyzer warnings that are artefacts of a dependency's opaque types rather
# than defects here. Keep this list short and justified, scoped to one file and
# one warning type each, so real issues elsewhere still surface.
[
  # Gettext.Backend expands into a `Gettext.Plural.plural/2` call built from an
  # inline %Expo.PluralForms{} literal; that struct is @opaque in Expo. Known
  # upstream false positive, the same entry every phoenix_kit_* package with its
  # own Gettext backend carries.
  {"lib/phoenix_kit_calendar/gettext.ex", :call_without_opaque}
]
