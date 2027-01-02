import 'package:catch_l10n/l10n.dart';

/// How long an offer stays open, in the unit it reads best in: "15 min",
/// "2 hours", "1 day".
String hostOfferValidityText(AppLocalizations l10n, int minutes) {
  const hour = 60;
  const day = 24 * hour;
  return minutes >= day && minutes % day == 0
      ? l10n.hostOfferValidityDays(count: minutes ~/ day)
      : minutes >= hour && minutes % hour == 0
      ? l10n.hostOfferValidityHours(count: minutes ~/ hour)
      : l10n.hostsEventDefaultsMinutes(minutes: minutes);
}
