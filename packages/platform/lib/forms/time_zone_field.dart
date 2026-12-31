import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_platform/time/time_zone_calendar.dart';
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
  });

  final String label;

  /// The zone's IANA name, such as "Asia/Kolkata".
  final String? value;

  /// The day the hours from UTC are shown for; summer time moves them.
  final DateTime on;

  /// Null locks the field.
  final ValueChanged<String>? onChanged;
  final String? help;
  final String? error;

  @override
  State<TimeZoneField> createState() => _TimeZoneFieldState();
}

class _TimeZoneFieldState extends State<TimeZoneField> {
  late List<CatchSelectionMenuItem<String>> _zones = _named(widget.on);

  @override
  void didUpdateWidget(TimeZoneField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.on != widget.on) _zones = _named(widget.on);
  }

  static List<CatchSelectionMenuItem<String>> _named(DateTime on) {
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
      for (final zone in timeZoneIdentifiers())
        CatchSelectionMenuItem(
          value: zone,
          label: timeZonePlaceName(zone),
          sublabel: [
            ?countries[zone],
            timeZoneOffsetLabel(zone, on),
          ].join(' · '),
          searchTerms: [zone, ...?cities[zone]],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final onChanged = widget.onChanged;
    return CatchChoiceField<String>(
      label: widget.label,
      value: widget.value,
      options: _zones,
      pinned: [for (final market in supportedCountryMarkets) market.timeZone],
      onChanged: onChanged == null ? null : (zone) => onChanged(zone!),
      help: widget.help,
      error: widget.error,
    );
  }
}
