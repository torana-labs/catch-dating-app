import 'package:catch_platform/cache/cache_tags.dart';

/// A guest detail two sources can disagree on, by its contract name.
enum ProgramGuestField { displayName, phoneE164, email }

/// One value a guest detail was given, and where it came from.
class ProgramGuestFieldOption {
  const ProgramGuestFieldOption({
    required this.assertionId,
    required this.value,
    required this.fromList,
    required this.observedAt,
    required this.current,
  });

  factory ProgramGuestFieldOption.fromMap(Map<Object?, Object?> map) =>
      ProgramGuestFieldOption(
        assertionId: map['assertionId']! as String,
        value: map['value'] as String?,
        fromList: map['source'] == 'manifestRow',
        observedAt: DateTime.fromMillisecondsSinceEpoch(
          (map['observedAtMillis']! as num).toInt(),
        ),
        current: map['current']! as bool,
      );

  /// Names this value when it is chosen.
  final String assertionId;

  /// Null when that source left it empty.
  final String? value;

  /// It came with a guest list; otherwise someone typed it.
  final bool fromList;
  final DateTime observedAt;

  /// The value in use now.
  final bool current;
}

/// A guest whose name, phone or email a later guest list gave differently.
class ProgramGuestDifference {
  const ProgramGuestDifference({
    required this.guestId,
    required this.displayName,
    required this.revision,
    required this.fields,
  });

  factory ProgramGuestDifference.fromMap(Map<Object?, Object?> map) =>
      ProgramGuestDifference(
        guestId: map['guestId']! as String,
        displayName: map['displayName']! as String,
        revision: (map['revision']! as num).toInt(),
        fields: {
          for (final field
              in (map['fields']! as List).cast<Map<Object?, Object?>>())
            ProgramGuestField.values.byName(field['fieldKey']! as String): [
              for (final option
                  in (field['options']! as List).cast<Map<Object?, Object?>>())
                ProgramGuestFieldOption.fromMap(option),
            ],
        },
      );

  final String guestId;
  final String displayName;
  final int revision;

  /// Each detail that differs, with the value in use first.
  final Map<ProgramGuestField, List<ProgramGuestFieldOption>> fields;
}

/// The guests waiting for an answer.
class ProgramGuestDifferences {
  const ProgramGuestDifferences({required this.guests, this.truncated = false});

  factory ProgramGuestDifferences.fromCallableData(Object? data) {
    if (data case {
      'guests': final List<Object?> guests,
      'truncated': final bool truncated,
    }) {
      return ProgramGuestDifferences(
        guests: List.unmodifiable(
          guests.cast<Map<Object?, Object?>>().map(
            ProgramGuestDifference.fromMap,
          ),
        ),
        truncated: truncated,
      );
    }
    throw const FormatException('Guest differences response was incomplete.');
  }

  final List<ProgramGuestDifference> guests;

  /// More guests differ than the list holds.
  final bool truncated;
}

/// The guests of one program still waiting for an answer, which adding a list
/// or settling a guest changes.
final class ProgramGuestDifferencesTag extends CacheTag {
  const ProgramGuestDifferencesTag(this.programId);

  final String programId;

  @override
  List<Object?> get props => [programId];
}
