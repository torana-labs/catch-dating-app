import 'package:flutter/foundation.dart';

/// What an organizer may still send to followers, and how much of it can also
/// go out on WhatsApp.
@immutable
class FollowerUpdateAllowance {
  const FollowerUpdateAllowance({this.nextUpdateAt, this.whatsapp});

  /// Reads the server's answer; null when it is not one this app knows.
  static FollowerUpdateAllowance? fromCallableData(Object? data) {
    if (data case {'updates': final Map updates, 'whatsapp': final Map sent}) {
      return FollowerUpdateAllowance(
        nextUpdateAt: _time(updates['nextAtMillis']),
        whatsapp: switch (sent) {
          {
            'available': true,
            'limit': final int limit,
            'days': final int days,
            'left': final int left,
          } =>
            FollowerWhatsappAllowance(
              limit: limit,
              days: days,
              left: left,
              nextAt: _time(sent['nextAtMillis']),
            ),
          _ => null,
        },
      );
    }
    return null;
  }

  static DateTime? _time(Object? millis) =>
      millis is int ? DateTime.fromMillisecondsSinceEpoch(millis) : null;

  /// When the next update can go; null when one can go now.
  final DateTime? nextUpdateAt;

  /// Null while this organizer's updates do not go out on WhatsApp.
  final FollowerWhatsappAllowance? whatsapp;
}

/// Updates an organizer may still send on WhatsApp in [days] days. Past
/// [limit], an update goes out in the app only.
@immutable
class FollowerWhatsappAllowance {
  const FollowerWhatsappAllowance({
    required this.limit,
    required this.days,
    required this.left,
    this.nextAt,
  });

  final int limit;
  final int days;
  final int left;

  /// When the next one can go on WhatsApp; null when one can go now.
  final DateTime? nextAt;
}
