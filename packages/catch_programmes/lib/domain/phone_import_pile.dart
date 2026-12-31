import 'package:catch_programmes/domain/phone_contact.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';

/// The contacts one host picked for one wedding and has not put on the guest
/// list yet. It stays on their phone: no workspace record is made from it
/// until they add someone.
class PhoneImportPile {
  PhoneImportPile({
    required this.accountId,
    required this.programId,
    required this.organizerId,
    required this.weddingName,
    required this.savedAt,
    required List<PhoneImportEntry> entries,
    Set<String> addedIds = const {},
    this.sharingAgreed = false,
  }) : entries = List.unmodifiable(entries),
       addedIds = Set.unmodifiable(addedIds);

  final String accountId;
  final String programId;
  final String organizerId;
  final String weddingName;

  /// When the host last changed it. A pile left alone is dropped by this.
  final DateTime savedAt;

  /// The people still to check, in the order they were picked.
  final List<PhoneImportEntry> entries;

  /// The opaque entry ids already on the guest list, so picking the same
  /// contact again does not put them back in the pile. No name or number.
  final Set<String> addedIds;

  /// The host said yes once to sharing what they add with the wedding's team.
  final bool sharingAgreed;

  int get left => entries.length;
  int get total => entries.length + addedIds.length;

  Map<String, Object?> toJson() => {
    'programId': programId,
    'organizerId': organizerId,
    'weddingName': weddingName,
    'savedAtMillis': savedAt.millisecondsSinceEpoch,
    'sharingAgreed': sharingAgreed,
    'addedIds': [...addedIds],
    'entries': [for (final entry in entries) _entryToJson(entry)],
  };

  /// Null when [value] is not a pile this version can read. The host picks
  /// again; nothing they added is lost, because that is on the guest list.
  static PhoneImportPile? fromJson(String accountId, Object? value) {
    if (value is! Map) return null;
    final programId = value['programId'];
    final organizerId = value['organizerId'];
    final weddingName = value['weddingName'];
    final savedAt = value['savedAtMillis'];
    final added = value['addedIds'];
    final entries = value['entries'];
    if (programId is! String ||
        organizerId is! String ||
        weddingName is! String ||
        savedAt is! int ||
        added is! List ||
        entries is! List) {
      return null;
    }
    final read = [for (final entry in entries) _entryFromJson(entry)];
    if (read.contains(null)) return null;
    return PhoneImportPile(
      accountId: accountId,
      programId: programId,
      organizerId: organizerId,
      weddingName: weddingName,
      savedAt: DateTime.fromMillisecondsSinceEpoch(savedAt),
      sharingAgreed: value['sharingAgreed'] == true,
      addedIds: added.whereType<String>().toSet(),
      entries: read.nonNulls.toList(),
    );
  }
}

Map<String, Object?> _entryToJson(PhoneImportEntry entry) => {
  'id': entry.id,
  'displayName': entry.displayName,
  'originalName': entry.originalName,
  'numbers': [
    for (final number in entry.numbers)
      {'value': number.value, 'label': number.label},
  ],
  'selectedPhone': entry.selectedPhone,
  'reviewedPhone': entry.reviewedInternationalPhone,
  'household': entry.household,
  'familySide': entry.familySide.name,
  'source': entry.source.name,
  'issue': entry.issue,
  'backupPhone': entry.backupPhone,
  'homeDialCode': entry.homeDialCode,
};

PhoneImportEntry? _entryFromJson(Object? value) {
  if (value is! Map) return null;
  final id = value['id'];
  final displayName = value['displayName'];
  final numbers = value['numbers'];
  if (id is! String || displayName is! String || numbers is! List) return null;
  return PhoneImportEntry(
    id: id,
    displayName: displayName,
    originalName: _text(value['originalName']) ?? '',
    numbers: [
      for (final number in numbers)
        if (number is Map && number['value'] is String)
          PhoneContactNumber(
            value: number['value'] as String,
            label: _text(number['label']) ?? '',
          ),
    ],
    selectedPhone: _text(value['selectedPhone']),
    reviewedInternationalPhone: _text(value['reviewedPhone']),
    household: _text(value['household']) ?? '',
    familySide:
        PhoneImportFamilySide.values.asNameMap()[value['familySide']] ??
        PhoneImportFamilySide.unassigned,
    source:
        PhoneImportEntrySource.values.asNameMap()[value['source']] ??
        PhoneImportEntrySource.systemContactPicker,
    issue: _text(value['issue']),
    backupPhone: _text(value['backupPhone']),
    homeDialCode: _text(value['homeDialCode']),
  );
}

String? _text(Object? value) => value is String ? value : null;
