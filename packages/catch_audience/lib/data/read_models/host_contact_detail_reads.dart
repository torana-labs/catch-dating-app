import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/read_limit_policy.dart';
import 'package:catch_platform/firebase/reduced_copies.dart';
import 'package:catch_platform/firebase/watch_documents.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// The directory row of one contact: its `hostContactSummaries` row and
/// whether an account is linked.
typedef HostContactSummaryRow = ({
  HostAudienceContact contact,
  bool linkedAccount,
});

/// The team's newest notes on one contact and whether older ones exist.
typedef HostContactNotes = ({List<HostCustomerNote> notes, bool truncated});

/// The newest calls the team logged with one contact and whether older ones
/// exist.
typedef HostContactCalls = ({List<HostCustomerOutreach> calls, bool truncated});

/// Manager listeners behind one person's page, each section its own
/// bounded read: the contact's `hostContactSummaries` row (name, endpoints,
/// tags, revision), its `hostContactDetailViews` document (traits, revenue
/// and the newest event rows, kept by the server's triggers) and its newest
/// `organizerContactNotes` and `organizerContactOutreach`. A host without
/// contact details or money reads the copies without them.
class HostContactDetailReads {
  const HostContactDetailReads(this._db);

  static const summaries = 'hostContactSummaries';
  static const views = 'hostContactDetailViews';
  static const notes = 'organizerContactNotes';
  static const outreach = 'organizerContactOutreach';

  /// The notes a person's page can show, newest first.
  static const shownNotes = ReadLimitPolicy.historyPage;

  /// The calls a person's page shows.
  static const shownCalls = 10;

  final FirebaseFirestore _db;

  /// The contact's directory row while it is listened to. A row of another
  /// organizer, or none, is not this organizer's contact.
  Stream<HostContactSummaryRow> watchSummary(
    String organizerId,
    String contactId,
  ) => withBackendErrorStream(
    () =>
        watchFullOrReduced(
          collection: summaries,
          levels: const [ReducedLevel.namesOnly],
          read: (path) => _db.collection(path).doc(contactId).snapshots(),
          nothingSaved: (snapshot) => snapshot.nothingSaved,
        ).map((snapshot) {
          final data = snapshot.data();
          if (data == null || data['organizerId'] != organizerId) {
            throw const FormatException(
              'The contact is not in this directory.',
            );
          }
          final row = data['row'];
          if (row is! Map) {
            throw const FormatException('Contact row is missing.');
          }
          return (
            contact: HostAudienceContact.fromMap(row),
            linkedAccount: data['linkedAccount'] == true,
          );
        }),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'watch organizer contact',
      resource: summaries,
    ),
  );

  /// The directory rows of up to [ReadLimitPolicy.multiIdChunk] contacts,
  /// by id, while listened to. An id with no row of this organizer (merged
  /// into another contact, removed or hidden) is left out.
  Stream<Map<String, HostContactSummaryRow>> watchSummaries(
    String organizerId,
    List<String> contactIds,
  ) {
    return watchFullOrReduced(
      collection: summaries,
      levels: const [ReducedLevel.namesOnly],
      read: (path) => watchDocumentsOneByOne(
        ids: contactIds,
        collection: _db.collection(path),
        read: (document) {
          final data = document.data();
          if (data?['organizerId'] != organizerId) return null;
          return switch (data?['row']) {
            final Map<Object?, Object?> row => (
              id: document.id,
              row: (
                contact: HostAudienceContact.fromMap(row),
                linkedAccount: data?['linkedAccount'] == true,
              ),
            ),
            _ => null,
          };
        },
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'watch organizer contacts by id',
          resource: summaries,
        ),
      ),
    ).map((rows) => {for (final (:id, :row) in rows) id: row});
  }

  /// The contact's traits, revenue and newest event rows while listened to.
  /// Until the server writes the view the read reports it missing.
  Stream<HostContactDetailFacts> watchFacts(
    String organizerId,
    String contactId,
  ) => withBackendErrorStream(
    () =>
        watchFullOrReduced(
          collection: views,
          levels: const [ReducedLevel.withoutMoney],
          read: (path) => _db.collection(path).doc(contactId).snapshots(),
          nothingSaved: (snapshot) => snapshot.nothingSaved,
        ).map((snapshot) {
          final data = snapshot.data();
          if (data == null || data['organizerId'] != organizerId) {
            throw const FormatException('The contact detail view is missing.');
          }
          return HostContactDetailFacts.fromMap(data);
        }),
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'watch organizer contact detail',
      resource: views,
    ),
  );

  /// The newest notes on the contact, latest first, and whether there are
  /// more than [shownNotes].
  // firestore-index: organizerContactNotes (organizerId:ASCENDING, contactId:ASCENDING, createdAt:DESCENDING, __name__:DESCENDING)
  Stream<HostContactNotes> watchNotes(String organizerId, String contactId) =>
      withBackendErrorStream(
        () => _db
            .collection(notes)
            .where('organizerId', isEqualTo: organizerId)
            .where('contactId', isEqualTo: contactId)
            .orderBy('createdAt', descending: true)
            .orderBy(FieldPath.documentId, descending: true)
            .limit(shownNotes + 1)
            .snapshots()
            .map((snapshot) {
              final rows = snapshot.docs
                  .take(shownNotes)
                  .map(_note)
                  .nonNulls
                  .toList(growable: false);
              return (
                notes: rows,
                truncated: snapshot.docs.length > shownNotes,
              );
            }),
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'watch organizer contact notes',
          resource: notes,
        ),
      );

  /// The newest calls logged with the contact, by when they happened.
  // firestore-index: organizerContactOutreach (organizerId:ASCENDING, contactId:ASCENDING, occurredAt:DESCENDING, __name__:DESCENDING)
  Stream<HostContactCalls> watchCalls(String organizerId, String contactId) =>
      withBackendErrorStream(
        () => _db
            .collection(outreach)
            .where('organizerId', isEqualTo: organizerId)
            .where('contactId', isEqualTo: contactId)
            .orderBy('occurredAt', descending: true)
            .orderBy(FieldPath.documentId, descending: true)
            .limit(shownCalls + 1)
            .snapshots()
            .map(
              (snapshot) => (
                calls: snapshot.docs
                    .take(shownCalls)
                    .map(_call)
                    .toList(growable: false),
                truncated: snapshot.docs.length > shownCalls,
              ),
            ),
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'watch organizer contact calls',
          resource: outreach,
        ),
      );
}

HostCustomerOutreach _call(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
  final data = doc.data();
  int millis(String field) => switch (data[field]) {
    final Timestamp value => value.millisecondsSinceEpoch,
    _ => throw FormatException('Logged call has no $field.'),
  };
  return HostCustomerOutreach.fromMap({
    ...data,
    'outreachId': doc.id,
    'occurredAtMillis': millis('occurredAt'),
    'createdAtMillis': millis('createdAt'),
    'updatedAtMillis': millis('updatedAt'),
  });
}

/// One note document as the detail callable returned it; a blank note is
/// not shown.
HostCustomerNote? _note(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
  final data = doc.data();
  final body = data['body'];
  if (body is! String || body.trim().isEmpty) return null;
  final createdAt = data['createdAt'];
  final updatedAt = data['updatedAt'];
  if (createdAt is! Timestamp || updatedAt is! Timestamp) {
    throw const FormatException('Contact note has no time.');
  }
  return HostCustomerNote.fromMap({
    'noteId': doc.id,
    'body': body,
    'authorUid': data['authorUid'],
    'createdAtMillis': createdAt.millisecondsSinceEpoch,
    'updatedAtMillis': updatedAt.millisecondsSinceEpoch,
    'revision': data['revision'],
  });
}
