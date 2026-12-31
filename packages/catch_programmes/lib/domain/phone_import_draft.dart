import 'package:catch_programmes/domain/phone_contact.dart';
import 'package:catch_programmes/domain/phone_import_number.dart';

enum PhoneImportFamilySide { unassigned, partnerOne, partnerTwo, both }

enum PhoneImportEntrySource { systemContactPicker, manualHouseholdMember }

/// Where a picked person stands: they can be added as they are, one of their
/// numbers is still to choose, or something about them needs a fix first.
enum PhoneImportEntryStage { ready, chooseNumber, fix }

/// What keeps a picked person off the guest list.
enum PhoneImportEntryProblem {
  refused,
  name,
  number,
  countryCode,
  digits,
  length,
}

/// One picked person as the host has them so far. It stays on their phone.
class PhoneImportEntry {
  PhoneImportEntry({
    required this.id,
    required this.displayName,
    required List<PhoneContactNumber> numbers,
    this.selectedPhone,
    this.familySide = PhoneImportFamilySide.unassigned,
    this.household = '',
    this.source = PhoneImportEntrySource.systemContactPicker,
    this.originalName = '',
    this.reviewedInternationalPhone,
    this.issue,
    this.backupPhone,
    this.homeDialCode,
  }) : numbers = List.unmodifiable(numbers);
  final String id;
  final String displayName;
  final List<PhoneContactNumber> numbers;
  final String? selectedPhone;
  final PhoneImportFamilySide familySide;
  final String household;
  final PhoneImportEntrySource source;
  final String originalName;
  final String? reviewedInternationalPhone;

  /// Why the guest list refused them, until something about them changes.
  final String? issue;

  /// The second of their numbers to keep, as it is saved in the contact.
  final String? backupPhone;

  /// The country code a number saved without one takes. Null leaves it out.
  final String? homeDialCode;

  /// The longest name or household the guest list takes.
  static const maxText = 140;

  /// The number as the host sees it, before formatting is taken off.
  String? get shownPhone => reviewedInternationalPhone ?? selectedPhone;

  /// How [number] reads: whole or not, and what it is good for.
  ({String? e164, PhoneImportNumberKind kind}) read(String number) =>
      readPhoneImportNumber(number, homeDialCode: homeDialCode);

  /// The first saved number that is the same as [number], when it is an
  /// earlier one.
  PhoneContactNumber? sameAs(PhoneContactNumber number) {
    final wanted = read(number.value).e164;
    if (wanted == null) return null;
    for (final earlier in numbers) {
      if (identical(earlier, number)) return null;
      if (read(earlier.value).e164 == wanted) return earlier;
    }
    return null;
  }

  /// The second number as it goes out: whole, and not the first one again.
  String? get backupForImport {
    final backup = backupPhone;
    if (backup == null) return null;
    final phone = read(backup).e164;
    return phone == phoneForImport ? null : phone;
  }

  /// The first thing to put right, or null when they can be added.
  PhoneImportEntryProblem? get problem {
    if (issue != null) return PhoneImportEntryProblem.refused;
    if (source == PhoneImportEntrySource.systemContactPicker) {
      if (selectedPhone == null) return PhoneImportEntryProblem.number;
      final chosen = read(shownPhone!);
      if (chosen.e164 == null) {
        return chosen.kind == PhoneImportNumberKind.countryCode
            ? PhoneImportEntryProblem.countryCode
            : PhoneImportEntryProblem.digits;
      }
    }
    if (displayName.trim().isEmpty) return PhoneImportEntryProblem.name;
    if (displayName.trim().length > maxText ||
        household.trim().length > maxText) {
      return PhoneImportEntryProblem.length;
    }
    return null;
  }

  PhoneImportEntryStage get stage => switch (problem) {
    null => PhoneImportEntryStage.ready,
    PhoneImportEntryProblem.number when numbers.length > 1 =>
      PhoneImportEntryStage.chooseNumber,
    _ => PhoneImportEntryStage.fix,
  };

  /// The first number as it goes out: whole, with its country code.
  String? get phoneForImport {
    final raw = shownPhone;
    return raw == null ? null : read(raw).e164;
  }

  bool get valid =>
      displayName.trim().isNotEmpty &&
      (source == PhoneImportEntrySource.manualHouseholdMember ||
          (selectedPhone != null &&
              numbers.any((number) => number.value == selectedPhone) &&
              phoneForImport != null));

  /// Any change takes [issue] off, because it was about what they had before.
  PhoneImportEntry copyWith({
    String? displayName,
    String? selectedPhone,
    bool clearPhone = false,
    String? reviewedInternationalPhone,
    bool clearReviewedPhone = false,
    PhoneImportFamilySide? familySide,
    String? household,
    List<PhoneContactNumber>? numbers,
    String? issue,
    String? backupPhone,
    bool clearBackup = false,
  }) => PhoneImportEntry(
    id: id,
    displayName: displayName ?? this.displayName,
    numbers: numbers ?? this.numbers,
    selectedPhone: clearPhone ? null : selectedPhone ?? this.selectedPhone,
    familySide: familySide ?? this.familySide,
    household: household ?? this.household,
    source: source,
    originalName: originalName,
    reviewedInternationalPhone: clearReviewedPhone
        ? null
        : reviewedInternationalPhone ?? this.reviewedInternationalPhone,
    issue: issue,
    backupPhone: clearBackup ? null : backupPhone ?? this.backupPhone,
    homeDialCode: homeDialCode,
  );
}

/// A stable local snapshot for testing/review. It is not a server import DTO.
/// Canonical WorkspaceRef, member rights, assertions and server idempotency must
/// be supplied by the CRM authority before a transport can consume this review.
class PhoneImportReview {
  PhoneImportReview({
    required this.reviewId,
    required List<PhoneImportEntry> entries,
  }) : entries = List.unmodifiable(entries);
  final String reviewId;
  final List<PhoneImportEntry> entries;
}
