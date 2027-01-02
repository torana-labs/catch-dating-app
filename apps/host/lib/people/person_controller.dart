import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_host_app/forms/offer_settings_state.dart';
import 'package:catch_host_app/people/duplicates/duplicates_controller.dart';
import 'package:catch_host_app/people/host_customers_controller.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'person_controller.g.dart';

/// One person from five listeners: the directory row (name, tags,
/// revision), the contact detail read model (attendance, revenue, nights),
/// the team's notes, the calls it logged and the organizer, whose
/// market currency spend is shown in. A write reaches the page through them.
/// An organizer read that fails does not fail the page: spend falls back to
/// the catalog default currency. Nor do the calls, which arrive after the
/// page and say so when they cannot be read. Where they came from, their
/// WhatsApp answers and their messages have no listener: the server reads
/// them once each time the page opens, and they arrive after it too.
@riverpod
HostPersonState hostPersonController(
  Ref ref,
  String organizerId,
  String contactId,
) {
  final summary = catchAsyncStateFromAsyncValue(
    ref.watch(hostContactSummaryRowProvider(organizerId, contactId)),
  );
  final facts = catchAsyncStateFromAsyncValue(
    ref.watch(hostContactDetailFactsProvider(organizerId, contactId)),
  );
  final notes = catchAsyncStateFromAsyncValue(
    ref.watch(hostContactNotesProvider(organizerId, contactId)),
  );
  final organizer = catchAsyncStateFromAsyncValue(
    ref.watch(watchOrganizerProvider(organizerId)),
  );
  final calls = catchAsyncStateFromAsyncValue(
    ref.watch(hostContactCallsProvider(organizerId, contactId)),
  );
  final record = catchAsyncStateFromAsyncValue(
    ref.watch(hostContactRecordProvider(organizerId, contactId)),
  );
  final row = summary.value;
  final view = facts.value;
  final latest = notes.value;
  if (row == null || view == null || latest == null || organizer.isLoading) {
    for (final part in [summary, facts, notes]) {
      if (part.hasError) {
        return HostPersonState(
          status: HostPersonStatus.error,
          error: part.error,
        );
      }
    }
    return const HostPersonState.loading();
  }
  return HostPersonState(
    status: HostPersonStatus.ready,
    calls: calls.value?.calls ?? const [],
    callsFailed: calls.value == null && calls.hasError,
    history: switch (record.value) {
      final record? => HostPersonHistory.fromRecord(record),
      null when record.hasError => const HostPersonHistory(
        status: HostPersonHistoryStatus.error,
      ),
      null => const HostPersonHistory.loading(),
    },
    marketCurrency: organizerMarketCurrency(
      organizer.hasData ? organizer.value : null,
    ),
    detail: HostAudienceContactDetail.fromReadModels(
      organizerId: organizerId,
      contact: row.contact,
      linkedAccount: row.linkedAccount,
      facts: view,
      notes: latest.notes,
      notesTruncated: latest.truncated,
    ),
  );
}

/// What the host started on this person, from the commands' own mutations.
@riverpod
HostPersonAttempts hostPersonAttempts(
  Ref ref,
  String organizerId,
  String contactId,
) {
  final message = ref.watch(HostPeopleCommands.messageMutation(contactId));
  final remove = ref.watch(HostCustomersController.removeMutation(contactId));
  final merges = ref
      .watch(hostPersonControllerProvider(organizerId, contactId))
      .merges;
  final undo = {
    for (final HostActiveContactMerge(:mergeReceiptId) in merges)
      mergeReceiptId: ref.watch(
        HostDuplicateCommands.undoMutation(mergeReceiptId),
      ),
  };
  return HostPersonAttempts(
    messaging: message.isPending,
    messageError: failedMutationError(message),
    removing: remove.isPending,
    removeError: failedMutationError(remove),
    undoing: {
      for (final MapEntry(:key, :value) in undo.entries)
        if (value.isPending) key,
    },
    undoErrors: {
      for (final MapEntry(:key, :value) in undo.entries)
        key: ?failedMutationError(value),
    },
  );
}

/// The existing contact commands the People pages use: add a note, set the
/// tags, and open a conversation with the person.
@riverpod
HostPeopleCommands hostPeopleCommands(Ref ref) =>
    HostPeopleCommands(ref.watch(hostContactsRepositoryProvider));

class HostPeopleCommands {
  const HostPeopleCommands(this._contacts);

  static final noteMutation = Mutation<HostCustomerNote>();
  static final tagsMutation = Mutation<void>();

  /// Keyed by the person's contact: the conversation, and the event it is
  /// about.
  static final messageMutation =
      Mutation<({String threadId, String? eventId})>();

  final HostContactsRepository _contacts;

  /// The most tags one person can carry.
  static const int tagLimit = 5;

  Future<HostCustomerNote> addNote({
    required String organizerId,
    required String contactId,
    required String body,
  }) => _contacts.createContactNote(
    organizerId: organizerId,
    contactId: contactId,
    body: body,
  );

  /// Replaces the person's tags with [labels], fenced by the record's
  /// revision.
  Future<void> setTags({
    required String organizerId,
    required String contactId,
    required int expectedRevision,
    required List<String> labels,
  }) => _contacts.mutateContact(
    organizerId: organizerId,
    contactId: contactId,
    expectedRevision: expectedRevision,
    manualTags: labels,
  );

  /// Opens (or finds) the Catch conversation with the person; returns its
  /// match id.
  Future<String> startConversation({
    required String organizerId,
    required String contactId,
  }) => _contacts.startContactConversation(
    organizerId: organizerId,
    contactId: contactId,
  );
}

/// The commands that start this screen's reads again.
@riverpod
HostPersonReadActions hostPersonReadActions(Ref ref) =>
    HostPersonReadActions(ref);

/// Starts the screen's reads again after a failure.
class HostPersonReadActions {
  HostPersonReadActions(this._ref);

  final Ref _ref;

  /// Restarts a person's listeners after a failure (the error retry).
  void refreshHostPerson(String organizerId, String contactId) {
    _ref
      ..invalidate(hostContactSummaryRowProvider(organizerId, contactId))
      ..invalidate(hostContactDetailFactsProvider(organizerId, contactId))
      ..invalidate(hostContactNotesProvider(organizerId, contactId))
      ..invalidate(hostContactCallsProvider(organizerId, contactId))
      ..invalidate(hostContactRecordProvider(organizerId, contactId));
  }

  /// Reads where they came from, their WhatsApp answers and their messages
  /// again after a failure; the rest of the page stays.
  void retryHostPersonHistory(String organizerId, String contactId) =>
      _ref.invalidate(hostContactRecordProvider(organizerId, contactId));
}
