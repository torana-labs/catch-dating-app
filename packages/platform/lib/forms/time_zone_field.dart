import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_platform/time/time_zone_calendar.dart';
import 'package:catch_platform/time/time_zone_catalog.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The time zone something happens in, picked by its city. A search finds a
/// zone by any city the app knows in it, so "Mumbai" finds Kolkata's, and the
/// zones of the countries the app serves come first. A new thing starts in the
/// zone of the organizer's market, which the caller passes as [value].
class TimeZoneField extends StatefulWidget with CatchOutlinedField {
  const TimeZoneField({
    super.key,
    required this.label,
    required this.value,
    required this.on,
    required this.onChanged,
    this.help,
    this.error,
    this.optional = false,
    this.placeholder,
  });

  final String label;

  /// The zone's IANA name, such as "Asia/Kolkata".
  final String? value;

  /// The day the hours from UTC are shown for; summer time moves them.
  final DateTime on;

  /// Null locks the field.
  ///
  /// It hears null only when an [optional] zone is taken out.
  final ValueChanged<String?>? onChanged;
  final String? help;
  final String? error;
  final bool optional;

  /// What the empty box says; null says "Choose one".
  final String? placeholder;

  @override
  State<TimeZoneField> createState() => _TimeZoneFieldState();
}

class _TimeZoneFieldState extends State<TimeZoneField> {
  late List<CatchSelectionMenuItem<String>> _zones = _named();

  @override
  void didUpdateWidget(TimeZoneField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.on != widget.on || oldWidget.value != widget.value) {
      _zones = _named();
    }
  }

  List<CatchSelectionMenuItem<String>> _named() {
    final TimeZoneField(:on, :value) = widget;
    final cities = <String, List<String>>{};
    for (final city in defaultCityOptions) {
      (cities[city.timeZone] ??= []).addAll([
        city.label,
        ...city.aliases.map((alias) => alias.replaceAll('-', ' ')),
      ]);
    }
    final countries = {
      for (final market in supportedCountryMarkets)
        market.timeZone: market.label,
    };
    return [
      // What was saved stays in the list, even a name no zone has: hosts could
      // once type anything.
      for (final zone in {...timeZoneIdentifiers(), ?value})
        CatchSelectionMenuItem(
          value: zone,
          label: timeZonePlace(zone),
          sublabel: [
            ?countries[zone],
            if (isIanaTimeZone(zone)) timeZoneUtcOffset(zone, on),
          ].join(' · '),
          searchTerms: [zone, ...?cities[zone]],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return CatchChoiceField<String>(
      label: widget.label,
      value: widget.value,
      options: _zones,
      pinned: [for (final market in supportedCountryMarkets) market.timeZone],
      onChanged: widget.onChanged,
      help: widget.help,
      error: widget.error,
      optional: widget.optional,
      placeholder: widget.placeholder,
    );
  }
}
