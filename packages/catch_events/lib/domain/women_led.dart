import 'package:meta/meta.dart';

/// What an organizer, or one of its events, says about being women-led: that
/// women lead or host it. It never limits who can come.
///
/// The organizer's word is the default for its events, and an event with a
/// [value] of its own overrides it. Only the server writes either one.
@immutable
class WomenLed {
  const WomenLed({this.value, this.lockedByAdmin = false});

  /// Reads the stored declaration; who set it and when stays on the server.
  static WomenLed? fromField(Object? field) => field is Map
      ? WomenLed(
          value: field['value'] is bool ? field['value'] as bool : null,
          lockedByAdmin: field['lockedByAdmin'] == true,
        )
      : null;

  /// Null on an event that follows its organizer.
  final bool? value;

  /// An admin turned the label off; a host cannot turn it on again.
  final bool lockedByAdmin;

  @override
  bool operator ==(Object other) =>
      other is WomenLed &&
      other.value == value &&
      other.lockedByAdmin == lockedByAdmin;

  @override
  int get hashCode => Object.hash(value, lockedByAdmin);
}
