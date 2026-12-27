import 'package:catch_account/account.dart';
import 'package:catch_audience/data/crm/host_crm_callable.dart';
import 'package:catch_audience/data/crm/host_roster_insight_reads.dart';
import 'package:catch_audience/data/read_models/host_contact_detail_reads.dart';
import 'package:catch_audience/data/read_models/host_contact_summary_reads.dart';
import 'package:catch_audience/domain/audience_tags.dart';
import 'package:catch_audience/domain/crm/crm_response_fields.dart';
import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_audience/domain/crm/host_contact_message.dart';
import 'package:catch_audience/domain/crm/host_crm_summary.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_audience/domain/crm/host_removed_person.dart';
import 'package:catch_kernel/read_model_family.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_platform/firebase/read_limit_policy.dart';
import 'package:catch_platform/firebase/scoped_read_models.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

export 'package:catch_audience/data/read_models/host_contact_detail_reads.dart'
    show HostContactCalls, HostContactNotes, HostContactSummaryRow;
export 'package:catch_audience/data/read_models/host_contact_summary_reads.dart'
    show HostContactDirectory;

part 'host_contacts_repository.g.dart';

// firestore-index: hostContactSummaries (organizerId:ASCENDING, lastSeenAtMillis:DESCENDING, __name__:DESCENDING)
// firestore-index: hostContactSummaries (organizerId:ASCENDING, row.segmentIds:CONTAINS, lastSeenAtMillis:DESCENDING, __name__:DESCENDING)
// firestore-index: hostContactSummaries (organizerId:ASCENDING, manualTagIds:CONTAINS, lastSeenAtMillis:DESCENDING, __name__:DESCENDING)
// firestore-index: hostContactSummaries (organizerId:ASCENDING, row.attendedEventCount:DESCENDING, __name__:DESCENDING)
// firestore-index: hostContactSummaries (organizerId:ASCENDING, row.segmentIds:CONTAINS, row.attendedEventCount:DESCENDING, __name__:DESCENDING)
// firestore-index: hostContactSummaries (organizerId:ASCENDING, manualTagIds:CONTAINS, row.attendedEventCount:DESCENDING, __name__:DESCENDING)
// firestore-index: hostContactSummaries (organizerId:ASCENDING, searchName:ASCENDING, __name__:ASCENDING)
// firestore-index: hostContactSummaries (organizerId:ASCENDING, row.segmentIds:CONTAINS, searchName:ASCENDING, __name__:ASCENDING)
// firestore-index: hostContactSummaries (organizerId:ASCENDING, manualTagIds:CONTAINS, searchName:ASCENDING, __name__:ASCENDING)
// firestore-index: hostContactMergeCandidateViews (organizerId:ASCENDING, updatedAtMillis:DESCENDING, __name__:DESCENDING)
class HostContactsRepository {
  const HostContactsRepository(
    this._functions, {
    required this.summaries,
    this.rosterInsights,
    this.mergeCandidates,
    HostContactDetailReads? detail,
  }) : _detailReads = detail;

  /// The duplicate review's read model (`hostContactMergeCandidateViews`).
  final ScopedReadModelReader? mergeCandidates;

  /// The directory read model, name searches included. It serves every
  /// directory query the app makes.
  final HostContactSummaryReads summaries;

  /// One person's page listeners: directory row, detail facts and notes.
  final HostContactDetailReads? _detailReads;

  HostContactDetailReads get _detail {
    final reads = _detailReads;
    if (reads == null) {
      throw StateError('A person needs the contact detail listeners.');
    }
    return reads;
  }

  /// The door's roster label listeners; reads need them.
  final HostRosterInsightReads? rosterInsights;

  final FirebaseFunctions _functions;

  /// The organizer's directory document (everyone's summary and segment
  /// counts) while it is listened to.
  Stream<HostContactDirectory> watchDirectory(String organizerId) =>
      summaries.watchDirectory(organizerId);

  /// The contacts of [query], [pageSize] at a time, every row shown kept
  /// live. Every query the People list makes is one the directory serves.
  LivePager<HostAudienceContact> watchContacts(
    String organizerId, {
    required HostAudienceQuery query,
    int pageSize = ReadLimitPolicy.directoryPage,
  }) => summaries.watchPages(organizerId, query: query, pageSize: pageSize);

  /// The event's roster labels as the server last evaluated them, with the
  /// member label shown, updated while it is listened to.
  Stream<HostEventRosterInsights> watchEventRosterInsights(String eventId) {
    final reads = rosterInsights;
    if (reads == null) {
      throw StateError('Roster labels need the roster insight listeners.');
    }
    return reads.watch(eventId);
  }

  /// One person's directory row, while it is listened to.
  Stream<HostContactSummaryRow> watchContactSummary(
    String organizerId,
    String contactId,
  ) => _detail.watchSummary(organizerId, contactId);

  /// Up to [ReadLimitPolicy.multiIdChunk] people's directory rows by id,
  /// while listened to; an id with no row is left out.
  Stream<Map<String, HostContactSummaryRow>> watchContactSummaries(
    String organizerId,
    List<String> contactIds,
  ) => _detail.watchSummaries(organizerId, contactIds);

  /// One person's traits, revenue and newest event rows, while listened to.
  Stream<HostContactDetailFacts> watchContactFacts(
    String organizerId,
    String contactId,
  ) => _detail.watchFacts(organizerId, contactId);

  /// The team's newest note on one person, while it is listened to.
  Stream<HostContactNotes> watchContactNotes(
    String organizerId,
    String contactId,
  ) => _detail.watchNotes(organizerId, contactId);

  /// The newest calls logged with one person, while listened to.
  Stream<HostContactCalls> watchContactCalls(
    String organizerId,
    String contactId,
  ) => _detail.watchCalls(organizerId, contactId);

  /// The people removed from People. Their records hold evidence the app may
  /// not read, so the server lists them.
  Future<HostRemovedPeople> removedContacts(String organizerId) => callHostCrm(
    _functions,
    name: 'listRemovedOrganizerContacts',
    payload: {'organizerId': organizerId},
    action: 'list removed people',
    parse: HostRemovedPeople.fromCallableData,
  );

  /// The group and automatic messages one person was sent. The person is a
  /// contact, an app account, or both.
  Future<HostContactMessages> contactMessages(
    String organizerId, {
    String? contactId,
    String? linkedUid,
  }) => callHostCrm(
    _functions,
    name: 'listOrganizerContactMessages',
    payload: {
      'organizerId': organizerId,
      'contactId': ?contactId,
      'linkedUid': ?linkedUid,
    },
    action: 'list group messages sent to a person',
    parse: HostContactMessages.fromCallableData,
  );

  /// The whole record of one person, history included. The page's facts have
  /// listeners; where they came from, the proof of their WhatsApp answers and
  /// their messages are kept where the app may not read, so the server does.
  /// @feature person-history
  Future<HostAudienceContactDetail> contactRecord(
    String organizerId,
    String contactId,
  ) => callHostCrm(
    _functions,
    name: 'getOrganizerContactDetail',
    payload: {'organizerId': organizerId, 'contactId': contactId},
    action: 'read a person’s history',
    parse: HostAudienceContactDetail.fromCallableData,
  );

  Future<HostCreatedCustomer> createContact({
    required String organizerId,
    required String displayName,
    String? phoneE164,
    String? email,
    String? initialNote,
  }) => callHostCrm(
    _functions,
    name: 'createOrganizerContact',
    payload: CreateOrganizerContactCallableRequest(
      organizerId: organizerId,
      displayName: displayName,
      phoneE164: phoneE164,
      email: email,
      initialNote: initialNote,
    ).toJson(),
    action: 'create organizer customer',
    parse: HostCreatedCustomer.fromCallableData,
  );

  Future<String> startContactConversation({
    required String organizerId,
    required String contactId,
  }) => callHostCrm(
    _functions,
    name: 'startOrganizerContactConversation',
    payload: StartOrganizerContactConversationCallableRequest(
      organizerId: organizerId,
      contactId: contactId,
    ).toJson(),
    action: 'start organizer customer conversation',
    parse: (data) => crmRequiredString(
      crmRequiredMap(data, 'customer conversation'),
      'matchId',
    ),
  );

  Future<void> mutateContact({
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
  }) => callHostCrm<Object?>(
    _functions,
    name: 'mutateOrganizerContact',
    payload: {
      'organizerId': organizerId,
      'contactId': contactId,
      'expectedRevision': expectedRevision,
      if (displayNameOverride != null || clearDisplayNameOverride)
        'displayNameOverride': displayNameOverride,
      if (updatePhoneE164) 'phoneE164': phoneE164,
      if (updateEmail) 'email': email,
      'whatsappAdminSuppressed': ?whatsappAdminSuppressed,
      'hidden': ?hidden,
      'manualTags': ?manualTags,
    },
    action: 'update organizer contact controls',
    parse: (value) => value,
  );

  Future<HostCustomerNote> createContactNote({
    required String organizerId,
    required String contactId,
    required String body,
  }) => callHostCrm(
    _functions,
    name: 'createOrganizerContactNote',
    payload: CreateOrganizerContactNoteCallableRequest(
      organizerId: organizerId,
      contactId: contactId,
      body: body,
    ).toJson(),
    action: 'add organizer contact note',
    parse: HostCustomerNote.fromCallableData,
  );

  Future<HostCustomerNote> mutateContactNote({
    required String organizerId,
    required String contactId,
    required String noteId,
    required int expectedRevision,
    required String body,
  }) => callHostCrm(
    _functions,
    name: 'mutateOrganizerContactNote',
    payload: MutateOrganizerContactNoteCallableRequest(
      organizerId: organizerId,
      contactId: contactId,
      noteId: noteId,
      expectedRevision: expectedRevision,
      body: body,
    ).toJson(),
    action: 'edit organizer contact note',
    parse: HostCustomerNote.fromCallableData,
  );

  Future<HostCustomerOutreach> recordContactOutreach({
    required String organizerId,
    required String contactId,
    required HostCustomerOutreachChannel channel,
    required HostCustomerOutreachOutcome outcome,
    String? note,
    DateTime? occurredAt,
  }) => callHostCrm(
    _functions,
    name: 'recordOrganizerContactOutreach',
    payload: RecordOrganizerContactOutreachCallableRequest(
      organizerId: organizerId,
      contactId: contactId,
      channel: channel.wireValue,
      outcome: outcome.wireValue,
      note: note,
      occurredAtMillis: occurredAt?.millisecondsSinceEpoch,
    ).toJson(),
    action: 'record organizer contact outreach',
    parse: HostCustomerOutreach.fromCallableData,
  );

  Future<HostAudienceExport> exportContacts(
    String organizerId, {
    HostAudienceSegment? segment,
    HostAudienceQuery query = const HostAudienceQuery(),
  }) => callHostCrm(
    _functions,
    name: 'exportOrganizerContacts',
    payload: ExportOrganizerContactsCallableRequest(
      organizerId: organizerId,
      segmentId: (segment ?? query.segment)?.wireValue,
      query: query.search,
      manualTagId: query.manualTagId,
      segmentIds: query.segments.isEmpty
          ? null
          : (query.segments.map((s) => s.wireValue).toList()..sort()),
      manualTagIds: query.manualTagIds.isEmpty
          ? null
          : (query.manualTagIds.toList()..sort()),
    ).toJson(),
    action: 'export organizer audience',
    parse: HostAudienceExport.fromCallableData,
  );

  /// The duplicate review, newest evidence first, [pageSize] pairs at a
  /// time, every pair kept live (the `listOrganizerContactMergeCandidates`
  /// callable is no longer called). A pair exists only while a verified
  /// claim or a proposed phone or email link joins two people, never from a
  /// name match. [readerUid] may show a pair again only if they marked it.
  LivePager<HostContactMergeCandidate> watchMergeCandidates(
    String organizerId, {
    required String readerUid,
    int pageSize = ReadLimitPolicy.historyPage,
  }) {
    final reader =
        mergeCandidates ??
        (throw StateError('This repository has no duplicate review.'));
    return reader
        .watchPages(
          collection: 'hostContactMergeCandidateViews',
          scopeId: organizerId,
          orderField: 'updatedAtMillis',
          descending: true,
          pageSize: pageSize,
        )
        .map(
          (view) => HostContactMergeCandidate.fromMap({
            ...view,
            'canReopen':
                view['decisionState'] == 'differentPeople' &&
                view['reviewedByUid'] == readerUid,
          }),
        );
  }

  Future<void> reviewMergeCandidate({
    required String organizerId,
    required HostContactMergeCandidate candidate,
    required bool differentPeople,
  }) => callHostCrm<Object?>(
    _functions,
    name: 'reviewOrganizerContactMergeCandidate',
    payload: ReviewOrganizerContactMergeCandidateCallableRequest(
      organizerId: organizerId,
      candidateId: candidate.candidateId,
      contactIds: candidate.contacts
          .map((contact) => contact.contactId)
          .toList(),
      decision: differentPeople ? 'differentPeople' : 'reopen',
      expectedRevision: candidate.decisionRevision,
    ).toJson(),
    action: 'review organizer contact merge candidate',
    parse: (value) => value,
  );

  /// Merges the pair into [survivorContactId], fenced by both records'
  /// revisions; returns the receipt an undo names.
  Future<HostContactMergeReceipt> mergeContacts({
    required String organizerId,
    required HostContactMergeCandidate candidate,
    required String survivorContactId,
    required bool confirmConflicts,
    required String idempotencyKey,
  }) {
    final survivor = candidate.contacts.singleWhere(
      (contact) => contact.contactId == survivorContactId,
    );
    final source = candidate.contacts.singleWhere(
      (contact) => contact.contactId != survivorContactId,
    );
    return callHostCrm(
      _functions,
      name: 'mergeOrganizerContacts',
      payload: MergeOrganizerContactsCallableRequest(
        organizerId: organizerId,
        survivorContactId: survivor.contactId,
        sourceContactId: source.contactId,
        survivorRevision: survivor.revision,
        sourceRevision: source.revision,
        confirmConflicts: confirmConflicts,
        idempotencyKey: idempotencyKey,
      ).toJson(),
      action: 'merge organizer contacts',
      parse: HostContactMergeReceipt.fromCallableData,
    );
  }

  /// Reverses one merge receipt: the facts it moved go back to the record
  /// they came from.
  Future<HostContactMergeReceipt> unmergeContacts({
    required String organizerId,
    required String mergeReceiptId,
    required String idempotencyKey,
  }) => callHostCrm(
    _functions,
    name: 'unmergeOrganizerContacts',
    payload: UnmergeOrganizerContactsCallableRequest(
      organizerId: organizerId,
      mergeReceiptId: mergeReceiptId,
      idempotencyKey: idempotencyKey,
    ).toJson(),
    action: 'undo organizer contact merge',
    parse: HostContactMergeReceipt.fromCallableData,
  );
}

// keepalive: account-free: Reuse the callable client for the contacts
// subdomain.
@Riverpod(keepAlive: true)
HostContactsRepository hostContactsRepository(Ref ref) {
  ref.watch(authenticatedSessionProvider);
  return HostContactsRepository(
    ref.watch(firebaseFunctionsProvider),
    summaries: HostContactSummaryReads(
      ScopedReadModelReader(
        ref.watch(firebaseFirestoreProvider),
        family: hostReadModels,
        actorId: () => ref.read(firebaseAuthProvider).currentUser?.uid,
      ),
    ),
    rosterInsights: HostRosterInsightReads(
      ref.watch(firebaseFirestoreProvider),
    ),
    mergeCandidates: ScopedReadModelReader(
      ref.watch(firebaseFirestoreProvider),
      family: hostReadModels,
      actorId: () => ref.read(firebaseAuthProvider).currentUser?.uid,
    ),
    detail: HostContactDetailReads(ref.watch(firebaseFirestoreProvider)),
  );
}

/// The organizer's contact directory document, as a listener.
@riverpod
Stream<HostContactDirectory> hostContactDirectory(
  Ref ref,
  String organizerId,
) => ref.watch(hostContactsRepositoryProvider).watchDirectory(organizerId);

/// Everyone's summary, kept current by the directory listener.
@riverpod
Future<HostCrmSummary> hostCrmSummary(Ref ref, String organizerId) async =>
    (await ref.watch(hostContactDirectoryProvider(organizerId).future)).summary;

/// The door's roster label read owner. It is a Firestore listener: it
/// declares no cache tags or lifetime, and writes never invalidate it; the
/// attendee writes the door makes reach it through the server's triggers.
@riverpod
Stream<HostEventRosterInsights> hostEventRosterInsights(
  Ref ref,
  String eventId,
) =>
    ref.watch(hostContactsRepositoryProvider).watchEventRosterInsights(eventId);

/// One person's directory row: name, endpoints, tags and revision. It is a
/// Firestore listener: writes never invalidate it, the server's projector
/// delivers them.
@riverpod
Stream<HostContactSummaryRow> hostContactSummaryRow(
  Ref ref,
  String organizerId,
  String contactId,
) => ref
    .watch(hostContactsRepositoryProvider)
    .watchContactSummary(organizerId, contactId);

/// One person's traits, revenue and newest event rows, as a listener on
/// the contact detail read model.
@riverpod
Stream<HostContactDetailFacts> hostContactDetailFacts(
  Ref ref,
  String organizerId,
  String contactId,
) => ref
    .watch(hostContactsRepositoryProvider)
    .watchContactFacts(organizerId, contactId);

/// The team's newest notes on one person, as a listener.
@riverpod
Stream<HostContactNotes> hostContactNotes(
  Ref ref,
  String organizerId,
  String contactId,
) => ref
    .watch(hostContactsRepositoryProvider)
    .watchContactNotes(organizerId, contactId);

/// The newest calls logged with one person, as a listener.
@riverpod
Stream<HostContactCalls> hostContactCalls(
  Ref ref,
  String organizerId,
  String contactId,
) => ref
    .watch(hostContactsRepositoryProvider)
    .watchContactCalls(organizerId, contactId);

/// One person's whole record with its history, read each time their page
/// opens.
@riverpod
Future<HostAudienceContactDetail> hostContactRecord(
  Ref ref,
  String organizerId,
  String contactId,
) => ref
    .watch(hostContactsRepositoryProvider)
    .contactRecord(organizerId, contactId);

/// The people removed from People, read when their list opens.
@riverpod
Future<HostRemovedPeople> hostRemovedPeople(Ref ref, String organizerId) {
  ref.providesTags({AudienceTags.removedPeople(organizerId)});
  return ref.watch(hostContactsRepositoryProvider).removedContacts(organizerId);
}

/// What one person was sent with others or automatically, read when their
/// conversation opens.
@riverpod
Future<HostContactMessages> hostContactMessages(
  Ref ref,
  String organizerId, {
  String? contactId,
  String? linkedUid,
}) => ref
    .watch(hostContactsRepositoryProvider)
    .contactMessages(organizerId, contactId: contactId, linkedUid: linkedUid);
