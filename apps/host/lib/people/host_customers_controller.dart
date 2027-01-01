import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/audience_tags.dart';
import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_removed_person.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_customers_controller.g.dart';

@riverpod
HostCustomersController hostCustomersController(Ref ref) =>
    HostCustomersController(
      ref.watch(hostContactsRepositoryProvider),
      ref.watch(cacheTagsProvider),
    );

typedef HostCustomerRemovalKey = ({
  String actorUid,
  String organizerId,
  String contactId,
});

class HostCustomersController {
  HostCustomersController(this._repository, this._tags);

  /// Keyed by the person's contact.
  static final removeMutation = Mutation<void>();
  static final detailsMutation = Mutation<void>();
  static final noteEditMutation = Mutation<HostCustomerNote>();
  static final callMutation = Mutation<HostCustomerOutreach>();
  static final restoreMutation = Mutation<void>();

  final HostContactsRepository _repository;
  final CacheTagRegistry _tags;
  final _removals =
      <HostCustomerRemovalKey, ({int revision, Future<void> future})>{};

  /// Hides the person from People, saved groups and group messages; the
  /// server keeps the record. Asking twice while a removal is saving joins
  /// the first request.
  Future<void> removeCustomer({
    required HostCustomerRemovalKey key,
    required int expectedRevision,
  }) {
    final pending = _removals[key];
    if (pending != null) {
      if (pending.revision != expectedRevision) {
        return Future<void>.error(
          StateError('A different removal is still pending.'),
        );
      }
      return pending.future;
    }
    late final Future<void> request;
    request =
        Future<void>.sync(
          () => _repository.mutateContact(
            organizerId: key.organizerId,
            contactId: key.contactId,
            expectedRevision: expectedRevision,
            hidden: true,
          ),
        ).whenComplete(() {
          if (identical(_removals[key]?.future, request)) _removals.remove(key);
        });
    _removals[key] = (revision: expectedRevision, future: request);
    return request;
  }

  /// Brings a removed person back to People; the directory listener shows
  /// them again.
  Future<void> restoreCustomer({
    required String organizerId,
    required HostRemovedPerson person,
  }) async {
    await _repository.mutateContact(
      organizerId: organizerId,
      contactId: person.contactId,
      expectedRevision: person.revision,
      hidden: false,
    );
    _tags.invalidate({AudienceTags.removedPeople(organizerId)});
  }

  Future<HostCreatedCustomer> createCustomer({
    required String organizerId,
    required String displayName,
    String? phoneE164,
    String? email,
    String? initialNote,
  }) => _repository.createContact(
    organizerId: organizerId,
    displayName: displayName,
    phoneE164: phoneE164,
    email: email,
    initialNote: initialNote,
  );

  Future<HostAudienceExport> exportCustomers({
    required String organizerId,
    HostAudienceSegment? segment,
    HostAudienceQuery query = const HostAudienceQuery(),
  }) => _repository.exportContacts(organizerId, segment: segment, query: query);

  Future<void> mutateCustomer({
    required String organizerId,
    required String contactId,
    required int expectedRevision,
    String? displayNameOverride,
    bool clearDisplayNameOverride = false,
    String? phoneE164,
    bool updatePhoneE164 = false,
    String? email,
    bool updateEmail = false,
    bool? whatsappAdminSuppressed,
    bool? hidden,
    List<String>? manualTags,
  }) => _repository.mutateContact(
    organizerId: organizerId,
    contactId: contactId,
    expectedRevision: expectedRevision,
    displayNameOverride: displayNameOverride,
    clearDisplayNameOverride: clearDisplayNameOverride,
    phoneE164: phoneE164,
    updatePhoneE164: updatePhoneE164,
    email: email,
    updateEmail: updateEmail,
    whatsappAdminSuppressed: whatsappAdminSuppressed,
    hidden: hidden,
    manualTags: manualTags,
  );

  Future<HostCustomerOutreach> recordOutreach({
    required String organizerId,
    required String contactId,
    required HostCustomerOutreachChannel channel,
    required HostCustomerOutreachOutcome outcome,
    String? note,
    DateTime? occurredAt,
  }) => _repository.recordContactOutreach(
    organizerId: organizerId,
    contactId: contactId,
    channel: channel,
    outcome: outcome,
    note: note,
    occurredAt: occurredAt,
  );

  Future<HostCustomerNote> editNote({
    required String organizerId,
    required String contactId,
    required HostCustomerNote note,
    required String body,
  }) => _repository.mutateContactNote(
    organizerId: organizerId,
    contactId: contactId,
    noteId: note.noteId,
    expectedRevision: note.revision,
    body: body,
  );
}
