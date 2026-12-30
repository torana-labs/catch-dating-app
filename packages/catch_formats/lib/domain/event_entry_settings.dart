import 'package:catch_kernel/event_entry_kind.dart';

/// Who one sign-up is for: `definitions/entry` in
/// contracts/shared/event_run_settings.schema.json. Every guest still books
/// their own place; a pair or team is people who asked to be kept together.
class EventEntrySettings {
  const EventEntrySettings({
    required this.kind,
    required this.minMembers,
    required this.maxMembers,
    this.placeSolo = true,
  });

  const EventEntrySettings.person()
    : this(kind: EventEntryKind.person, minMembers: 1, maxMembers: 1);

  /// People sign up together to fill one group of [size].
  EventEntrySettings.together(int size)
    : this(
        kind: size == 2 ? EventEntryKind.pair : EventEntryKind.team,
        minMembers: 2,
        maxMembers: size,
      );

  factory EventEntrySettings.fromJson(Map<String, dynamic> json) {
    final kind = EventEntryKind.values.asNameMap()[json['kind']];
    // A kind this build does not know reads as everyone coming alone.
    if (kind == null) return const EventEntrySettings.person();
    return EventEntrySettings(
      kind: kind,
      minMembers: (json['minMembers'] as num).toInt(),
      maxMembers: (json['maxMembers'] as num).toInt(),
      placeSolo: json['placeSolo'] as bool? ?? true,
    );
  }

  final EventEntryKind kind;
  final int minMembers;
  final int maxMembers;

  /// Whether someone who comes alone gets a place in a group.
  final bool placeSolo;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'minMembers': minMembers,
    'maxMembers': maxMembers,
    'placeSolo': placeSolo,
  };

  @override
  bool operator ==(Object other) =>
      other is EventEntrySettings &&
      other.kind == kind &&
      other.minMembers == minMembers &&
      other.maxMembers == maxMembers &&
      other.placeSolo == placeSolo;

  @override
  int get hashCode => Object.hash(kind, minMembers, maxMembers, placeSolo);
}
