import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/cache_policy.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/listener_first_value.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_page_repository.g.dart';

/// Reads the page record the website draws from. The apps never write it:
/// the server rebuilds it when the organizer, an event or a review changes.
class OrganizerPageRepository {
  const OrganizerPageRepository(this._db, this._functions, this._clock);

  static const _collectionPath = 'organizerPublicPage';

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final AppClock _clock;

  /// The published page; null while there is none. Offline, a page this
  /// device has never read reports that nothing is saved instead of reading as
  /// missing.
  Stream<OrganizerPage?> watchPage(String organizerId) =>
      withBackendErrorStream(
        () => _db
            .collection(_collectionPath)
            .doc(organizerId)
            .snapshots()
            .where((doc) => doc.exists || !doc.metadata.isFromCache)
            .firstValueWithin(CachePolicies.listener.firstLoad, clock: _clock)
            .map((doc) {
              final data = doc.data();
              return data == null ? null : OrganizerPage.fromPage(data);
            }),
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'watch organizer page',
          resource: _collectionPath,
        ),
      );

  /// The page as publishing now would build it, for the organizer's team;
  /// null while something a page cannot do without is missing.
  Future<OrganizerPage?> previewPage(String organizerId) =>
      withBackendErrorContext(
        () async {
          final result = await _functions
              .httpsCallable('manageOrganizerOwnerPage')
              .call<Object?>({
                'organizerId': organizerId,
                'requestId': 'preview',
                'action': 'preview',
              });
          final page = switch (result.data) {
            {'preview': {'organizerPage': final page}} => page,
            _ => throw const FormatException('The preview has no page.'),
          };
          return page is Map
              ? OrganizerPage.fromPage(Map<String, dynamic>.from(page))
              : null;
        },
        context: const BackendErrorContext(
          service: BackendService.functions,
          action: 'preview organizer page',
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
