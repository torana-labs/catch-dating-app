import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_l10n/l10n.dart';

/// One setting the event defaults page saves on change, by the name the
/// server keeps it under.
enum HostEventDefault {
  startingPrice('startingPriceMinor'),
  places('places'),
  waitlist('waitlistEnabled'),
  askToJoin('bookingMode'),
  duration('usualDurationMinutes'),
  timezone('timezone'),
  venue('preferredVenueId'),
  refunds('refundPolicy'),
  offerValidity('offerValidityMinutes'),
  offerMessage('offerMessageTemplate');

  const HostEventDefault(this._key);

  final String _key;

  /// Set one tap at a time, so several changes are one.
  bool get _stepped => this == startingPrice || this == places;

  /// What [preferences] have here; null while nothing is set.
  Object? of(ManagerEventSetupPreferences preferences) =>
      preferences.toSparseJson()[_key];

  /// [preferences] with [value] here and everything else as it was.
  ManagerEventSetupPreferences restore(
    ManagerEventSetupPreferences preferences,
    Object? value,
  ) => ManagerEventSetupPreferences.fromSparseJson({
    ...preferences.toSparseJson()..remove(_key),
    _key: ?value,
  });

  String label(AppLocalizations l10n) => switch (this) {
    startingPrice => l10n.hostEventSettingsStartingPrice,
    places => l10n.hostEventSettingsPlaces,
    waitlist => l10n.hostEventSettingsWaitlistWhenFull,
    askToJoin => l10n.hostEventSettingsAskToJoin,
    duration => l10n.hostsEventDefaultsUsualDuration,
    timezone => l10n.hostsPrivateEventTimezone,
    venue => l10n.hostEventsDefaultsVenue,
    refunds => l10n.hostEventSettingsRefunds,
    offerValidity => l10n.hostsEventDefaultsOfferValidity,
    offerMessage => l10n.hostsEventDefaultsMessageTemplate,
  };

  /// How many of these [preferences] have.
  static int countSet(ManagerEventSetupPreferences preferences) =>
      values.where((setting) => setting.of(preferences) != null).length;
}

/// One change to the defaults, and what it replaced, so it can be undone.
class HostEventDefaultChange {
  const HostEventDefaultChange({
    required this.setting,
    required this.before,
    required this.after,
  });

  /// What a save from [current] to [next] changes. Taps on a price or a
  /// number of places that follow [last] are one change with it, so undoing
  /// it undoes them all.
  static HostEventDefaultChange? between(
    ManagerEventSetupPreferences current,
    ManagerEventSetupPreferences next, {
    HostEventDefaultChange? last,
  }) {
    for (final setting in HostEventDefault.values) {
      final before = setting.of(current);
      final after = setting.of(next);
      if (before == after) continue;
      final continues =
          setting._stepped && last?.setting == setting && last?.after == before;
      return HostEventDefaultChange(
        setting: setting,
        before: continues ? last?.before : before,
        after: after,
      );
    }
    return null;
  }

  final HostEventDefault setting;
  final Object? before;
  final Object? after;

  bool isIn(ManagerEventSetupPreferences preferences) =>
      setting.of(preferences) == after;

  /// [preferences] without this change; null when the setting has changed
  /// again since, or is back already.
  ManagerEventSetupPreferences? undo(
    ManagerEventSetupPreferences preferences,
  ) => isIn(preferences) && before != after
      ? setting.restore(preferences, before)
      : null;
}
