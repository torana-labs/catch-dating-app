import 'dart:convert';
import 'dart:math';

import 'package:catch_programmes/data/phone_contact_picker.dart';
import 'package:catch_programmes/domain/phone_contact.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_programmes/domain/phone_import_pile.dart';
import 'package:flutter/foundation.dart';

enum PhoneImportNotice {
  cancelled,
  denied,
  unavailable,
  failed,
  tooMany,
  reviewLimit,
  empty,
  alreadyAdded,
}

// provider-graph: ownership-listenable:PhoneImportController:reactive-state planned CAT156 -- PhoneImportController is a verified existing business-state Listenable owner (the EventPreferencesEditorController entry is the shared abstract base). Migrate its manual loaded/operation/error publication to an immutable generated owner in the bounded CAT156 slice, preserving identity, cancellation, in-flight deduplication and any journal/idempotency guarantees.
/// The pile of picked contacts one host is working through: who is left, what
/// each still needs, and how many are on the guest list already. Submission
/// uses the canonical adapter; the keeper saves each change on this phone.
class PhoneImportController extends ChangeNotifier {
  PhoneImportController({required this.picker, this.contactReferenceId});

  /// How many contacts a pile holds. They go out in lots of 100.
  static const limit = 300;

  final String Function(String localContactId)? contactReferenceId;
  final PhoneContactPicker picker;
  final Map<String, String> _localIds = {};
  List<PhoneImportEntry> _entries = [];
  Set<String> _added = {};
  bool _picking = false;
  bool _submissionLocked = false;
  bool _sharingAgreed = false;
  bool _disposed = false;
  bool _kept = true;
  int _generation = 0;
  PhoneImportNotice? _notice;
  List<PhoneImportEntry> get entries => List.unmodifiable(_entries);
  bool get picking => _picking;
  bool get interactionLocked => _picking || _submissionLocked;
  void setSubmissionLocked(bool value) {
    if (_disposed || value == _submissionLocked) return;
    _submissionLocked = value;
    _changed();
  }

  PhoneImportNotice? get notice => _notice;

  /// The host said yes to sharing what they add with the wedding's team. It
  /// is asked once for a wedding.
  bool get sharingAgreed => _sharingAgreed;

  Set<String> get addedIds => Set.unmodifiable(_added);
  int get added => _added.length;
  int get total => _entries.length + _added.length;

  List<PhoneImportEntry> get ready => _at(PhoneImportEntryStage.ready);
  List<PhoneImportEntry> get toChoose =>
      _at(PhoneImportEntryStage.chooseNumber);
  List<PhoneImportEntry> get toFix => _at(PhoneImportEntryStage.fix);
  List<PhoneImportEntry> _at(PhoneImportEntryStage stage) => [
    for (final entry in _entries)
      if (entry.stage == stage) entry,
  ];

  PhoneImportEntry? entry(String id) =>
      _entries.where((entry) => entry.id == id).firstOrNull;

  /// The numbers more than one person in the pile would be added with.
  Set<String> get sharedPhones {
    final keys = <String, int>{};
    for (final entry in _entries) {
      if ((entry.phoneForImport ?? entry.selectedPhone) case final value?) {
        final key = phoneSelectionKey(value);
        keys[key] = (keys[key] ?? 0) + 1;
      }
    }
    return keys.entries
        .where((entry) => entry.value > 1)
        .map((entry) => entry.key)
        .toSet();
  }

  bool sharesPhone(PhoneImportEntry entry) {
    final phone = entry.phoneForImport ?? entry.selectedPhone;
    return phone != null && sharedPhones.contains(phoneSelectionKey(phone));
  }

  /// Whether the pile is saved on this phone. False once a save fails.
  bool get kept => _kept;
  void setKept(bool value) {
    if (_disposed || value == _kept) return;
    _kept = value;
    _changed();
  }

  /// Opens the pile this phone kept.
  void restore(PhoneImportPile pile) {
    if (_disposed || total > 0) return;
    _entries = [...pile.entries];
    _added = {...pile.addedIds};
    _sharingAgreed = pile.sharingAgreed;
    _changed();
  }

  Future<void> pickContacts() async {
    if (interactionLocked || _disposed) return;
    final generation = _generation;
    _picking = true;
    _notice = null;
    _changed();
    PhoneContactPickerResult result;
    try {
      result = await picker.pickContacts();
    } catch (_) {
      // Native failures intentionally become the user-visible failed notice.
      // Contact payloads must never enter logs.
      result = PhoneContactPickerResult(PhoneContactPickerStatus.failed);
    }
    if (_disposed || generation != _generation) return;
    _picking = false;
    _notice = switch (result.status) {
      PhoneContactPickerStatus.cancelled => PhoneImportNotice.cancelled,
      PhoneContactPickerStatus.denied => PhoneImportNotice.denied,
      PhoneContactPickerStatus.unavailable => PhoneImportNotice.unavailable,
      PhoneContactPickerStatus.failed => PhoneImportNotice.failed,
      PhoneContactPickerStatus.tooMany => PhoneImportNotice.tooMany,
      PhoneContactPickerStatus.selected => _take(result.contacts),
    };
    _changed();
  }

  PhoneImportNotice? _take(List<PhoneContact> contacts) {
    if (contacts.isEmpty) return PhoneImportNotice.empty;
    final waiting = {for (final entry in _entries) entry.id};
    final picked = <String, PhoneContact>{
      for (final contact in contacts) _idFor(contact): contact,
    };
    final fresh = [
      for (final id in picked.keys)
        if (!waiting.contains(id) && !_added.contains(id)) id,
    ];
    if (_entries.length + fresh.length > limit) {
      return PhoneImportNotice.reviewLimit;
    }
    for (final MapEntry(key: id, value: contact) in picked.entries) {
      if (waiting.contains(id)) {
        _addNumbers(id, contact.numbers);
      } else if (fresh.contains(id)) {
        _entries.add(
          PhoneImportEntry(
            id: id,
            displayName: contact.displayName,
            originalName: contact.displayName,
            numbers: contact.numbers,
            selectedPhone: contact.numbers.length == 1
                ? contact.numbers.single.value
                : null,
          ),
        );
      }
    }
    return picked.keys.any(_added.contains)
        ? PhoneImportNotice.alreadyAdded
        : null;
  }

  String _idFor(PhoneContact contact) => _localIds.putIfAbsent(
    contact.localId,
    () => contactReferenceId?.call(contact.localId) ?? _id(),
  );

  /// Picking someone again brings any number saved for them since.
  void _addNumbers(String id, List<PhoneContactNumber> found) {
    final index = _entries.indexWhere((entry) => entry.id == id);
    final entry = _entries[index];
    final known = {for (final n in entry.numbers) phoneSelectionKey(n.value)};
    final fresh = [
      for (final number in found)
        if (known.add(phoneSelectionKey(number.value))) number,
    ];
    if (fresh.isEmpty) return;
    _entries[index] = entry.copyWith(numbers: [...entry.numbers, ...fresh]);
  }

  void rename(String id, String name) =>
      _update(id, (entry) => entry.copyWith(displayName: name));
  void choosePhone(String id, String? phone) => _update(
    id,
    (entry) => phone == null || entry.numbers.any((n) => n.value == phone)
        ? entry.copyWith(
            selectedPhone: phone,
            clearPhone: phone == null,
            clearReviewedPhone: true,
          )
        : entry,
  );
  void reviewInternationalPhone(String id, String value) =>
      _update(id, (entry) => entry.copyWith(reviewedInternationalPhone: value));

  void assignFamilySide(String id, PhoneImportFamilySide side) =>
      _update(id, (entry) => entry.copyWith(familySide: side));
  void assignHousehold(String id, String value) =>
      _update(id, (entry) => entry.copyWith(household: value));

  /// Takes someone out of the pile without adding them.
  void remove(String id) {
    if (interactionLocked || _disposed) return;
    _entries.removeWhere((entry) => entry.id == id);
    _changed();
  }

  /// Puts someone in the pile who has no phone contact; returns their id.
  String? addHouseholdMember({required String name, String household = ''}) {
    if (interactionLocked || _disposed || _entries.length >= limit) return null;
    final id = _id();
    _entries.add(
      PhoneImportEntry(
        id: id,
        displayName: name,
        numbers: const [],
        household: household,
        source: PhoneImportEntrySource.manualHouseholdMember,
      ),
    );
    _changed();
    return id;
  }

  void agreeToShare() {
    if (_disposed || _sharingAgreed) return;
    _sharingAgreed = true;
    _changed();
  }

  /// These people are on the guest list: they leave the pile and count.
  void markAdded(Iterable<String> ids) {
    if (_disposed) return;
    final gone = ids.toSet();
    _entries.removeWhere((entry) => gone.contains(entry.id));
    _added.addAll(gone);
    _changed();
  }

  /// The guest list refused these people, each with why.
  void markIssues(Map<String, String> issues) {
    if (_disposed) return;
    _entries = [
      for (final entry in _entries)
        issues.containsKey(entry.id)
            ? entry.copyWith(issue: issues[entry.id])
            : entry,
    ];
    _changed();
  }

  /// What is about to be added, under an id of its own.
  static PhoneImportReview review(List<PhoneImportEntry> entries) =>
      PhoneImportReview(reviewId: _id(), entries: entries);

  /// Empties the pile. Who is on the guest list stays there.
  void discard() {
    if (_submissionLocked || _disposed) return;
    _generation++;
    _picking = false;
    _entries = [];
    _notice = null;
    _changed();
  }

  void _update(String id, PhoneImportEntry Function(PhoneImportEntry) update) {
    if (interactionLocked || _disposed) return;
    final index = _entries.indexWhere((entry) => entry.id == id);
    if (index < 0) return;
    _entries[index] = update(_entries[index]);
    _changed();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  static String _id() =>
      base64Url.encode(List.generate(18, (_) => Random.secure().nextInt(256)));
  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _entries.clear();
    _localIds.clear();
    super.dispose();
  }
}
