import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/cache_policy.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/listener_first_value.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_page_repository.g.dart';

/// Reads the page records the website draws from: an organizer's page, and
/// the page of each of their events. The apps never write those: the server
/// rebuilds them together when the organizer, an event or a review changes.
/// The team's notes change through the server's own command.
class OrganizerPageRepository {
  const OrganizerPageRepository(this._db, this._functions, this._clock);

  static const _collectionPath = 'organizerPublicPage';
  static const _eventCollectionPath = 'eventPublicPage';

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final AppClock _clock;

  /// The published page; null while there is none. Offline, a page this
  /// device has never read reports that nothing is saved instead of reading as
  /// missing.
  Stream<OrganizerPage?> watchPage(String organizerId) =>
      _watch(_collectionPath, organizerId, OrganizerPage.fromPage);

  /// One event's published page, on the same terms as [watchPage].
  Stream<EventPage?> watchEventPage(String eventId) =>
      _watch(_eventCollectionPath, eventId, EventPage.fromPage);

  /// The page as publishing now would build it, for the organizer's team;
  /// null while something a page cannot do without is missing.
  Future<OrganizerPage?> previewPage(String organizerId) => _preview(
    {'organizerId': organizerId},
    'organizerPage',
    OrganizerPage.fromPage,
  );

  /// One of the organizer's events as publishing it now would show it.
  Future<EventPage?> previewEventPage({
    required String organizerId,
    required String eventId,
  }) => _preview(
    {'organizerId': organizerId, 'eventId': eventId},
    'eventPage',
    EventPage.fromPage,
  );

  /// Puts a note on the page. The same [requestId] again is the same note, so
  /// a retry never adds a second one.
  Future<void> addNote({
    required String organizerId,
    required String requestId,
    required String text,
    required bool pinned,
  }) => _changeNotes(
    ManageOrganizerOwnerPageCallableRequest(
      organizerId: organizerId,
      requestId: requestId,
      action: 'addNote',
      text: text,
      pinned: pinned,
    ),
  );

  /// Pins a note, which unpins any other, or unpins it.
  Future<void> pinNote({
    required String organizerId,
    required String requestId,
    required String noteId,
    required bool pinned,
  }) => _changeNotes(
    ManageOrganizerOwnerPageCallableRequest(
      organizerId: organizerId,
      requestId: requestId,
      action: 'pinNote',
      noteId: noteId,
      pinned: pinned,
    ),
  );

  /// Takes a note off the page.
  Future<void> removeNote({
    required String organizerId,
    required String requestId,
    required String noteId,
  }) => _changeNotes(
    ManageOrganizerOwnerPageCallableRequest(
      organizerId: organizerId,
      requestId: requestId,
      action: 'removeNote',
      noteId: noteId,
    ),
  );

  Future<void> _changeNotes(ManageOrganizerOwnerPageCallableRequest request) =>
      withBackendErrorContext(
        () => _functions
            .httpsCallable('manageOrganizerOwnerPage')
            .call<Object?>(request.toJson()),
        context: BackendErrorContext(
          service: BackendService.functions,
          action: request.action,
          resource: 'organizers',
        ),
      );

  Stream<T?> _watch<T>(
    String collection,
    String id,
    T Function(Map<String, dynamic>) read,
  ) => withBackendErrorStream(
    () => _db
        .collection(collection)
        .doc(id)
        .snapshots()
        .where((doc) => doc.exists || !doc.metadata.isFromCache)
        .firstValueWithin(CachePolicies.listener.firstLoad, clock: _clock)
        .map((doc) {
          final data = doc.data();
          return data == null ? null : read(data);
        }),
    context: BackendErrorContext(
      service: BackendService.firestore,
      action: 'watch public page',
      resource: collection,
    ),
  );

  Future<T?> _preview<T>(
    Map<String, Object> of,
    String page,
    T Function(Map<String, dynamic>) read,
  ) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('manageOrganizerOwnerPage')
          .call<Object?>({...of, 'requestId': 'preview', 'action': 'preview'});
      final preview = switch (result.data) {
        {'preview': final Map<Object?, Object?> preview} => preview,
        _ => throw const FormatException('The preview has no pages.'),
      };
      return switch (preview[page]) {
        final Map<Object?, Object?> data => read(
          Map<String, dynamic>.from(data),
        ),
        _ => null,
      };
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'preview public page',
      resource: _collectionPath,
    ),
  );
}

// keepalive: account-free: one stateless client for public page records and
// the team's preview; it holds no account data.
@Riverpod(keepAlive: true)
OrganizerPageRepository organizerPageRepository(Ref ref) =>
    OrganizerPageRepository(
      ref.watch(firebaseFirestoreProvider),
      ref.watch(firebaseFunctionsProvider),
      ref.watch(appClockProvider),
    );

@riverpod
Stream<OrganizerPage?> watchOrganizerPage(Ref ref, String organizerId) =>
    ref.watch(organizerPageRepositoryProvider).watchPage(organizerId);

/// Read each time the preview opens, so it shows the page as it is now.
@riverpod
Future<OrganizerPage?> organizerPagePreview(Ref ref, String organizerId) =>
    ref.watch(organizerPageRepositoryProvider).previewPage(organizerId);

@riverpod
Stream<EventPage?> watchEventPage(Ref ref, String eventId) =>
    ref.watch(organizerPageRepositoryProvider).watchEventPage(eventId);

/// Read each time the preview opens, as [organizerPagePreview] is.
@riverpod
Future<EventPage?> eventPagePreview(
  Ref ref, {
  required String organizerId,
  required String eventId,
}) => ref
    .watch(organizerPageRepositoryProvider)
    .previewEventPage(organizerId: organizerId, eventId: eventId);
