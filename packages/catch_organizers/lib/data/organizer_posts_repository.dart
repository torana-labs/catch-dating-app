import 'package:catch_organizers/data/organizer_callable_responses.dart';
import 'package:catch_organizers/domain/follower_update_allowance.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/read_limit_policy.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show CreateOrganizerPostCallableRequest;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_posts_repository.g.dart';

class OrganizerPostsRepository {
  const OrganizerPostsRepository(this._db, this._functions);

  static const weeklyQuota = 3;
  static const _organizersCollectionPath = 'organizers';
  static const _postsCollectionPath = 'posts';

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> _postsRef(String organizerId) => _db
      .collection(_organizersCollectionPath)
      .doc(organizerId)
      .collection(_postsCollectionPath);

  Stream<int> watchRemainingWeeklyQuota({
    required String organizerId,
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    final windowStart = Timestamp.fromDate(
      referenceNow.subtract(const Duration(days: 7)),
    );

    return withBackendErrorStream(
      () => _postsRef(organizerId)
          .where('createdAt', isGreaterThanOrEqualTo: windowStart)
          .limit(ReadLimitPolicy.boundedWorkingSet)
          .snapshots()
          .map((snap) {
            final activeCount = snap.docs
                .where((doc) => doc.data()['status'] == 'active')
                .length;
            return (weeklyQuota - activeCount).clamp(0, weeklyQuota).toInt();
          }),
      context: const BackendErrorContext(
        service: BackendService.firestore,
        action: 'watch organizer post quota',
        resource: _organizersCollectionPath,
      ),
    );
  }

  /// The words of the organizer's newest follower updates by post id. A
  /// removed update is left out.
  Stream<Map<String, String>> watchPostTexts(String organizerId) =>
      withBackendErrorStream(
        () => _postsRef(organizerId)
            .orderBy('createdAt', descending: true)
            .limit(ReadLimitPolicy.boundedWorkingSet)
            .snapshots()
            .map(
              (snap) => {
                for (final doc in snap.docs)
                  if (doc.data() case {
                    'status': 'active',
                    'text': final String text,
                  })
                    doc.id: text,
              },
            ),
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'watch organizer post texts',
          resource: _organizersCollectionPath,
        ),
      );

  Future<CreateOrganizerPostCallableResponse> createPost({
    required String organizerId,
    required String requestId,
    required String text,
    String? eventId,
    String? photoPath,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('createOrganizerPost')
          .call<Object?>(
            CreateOrganizerPostCallableRequest(
              organizerId: organizerId,
              requestId: requestId,
              text: text,
              eventId: eventId,
              photoPath: photoPath,
            ).toJson(),
          );
      return CreateOrganizerPostCallableResponse.fromCallableData(result.data);
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'create organizer post',
      resource: _organizersCollectionPath,
    ),
  );

  /// How much the organizer may still send; null from a server that does not
  /// count yet.
  Future<FollowerUpdateAllowance?> followerUpdateAllowance(
    String organizerId,
  ) async {
    try {
      return await withBackendErrorContext(
        () async => FollowerUpdateAllowance.fromCallableData(
          (await _functions
                  .httpsCallable('getFollowerUpdateAllowance')
                  .call<Object?>({'organizerId': organizerId}))
              .data,
        ),
        context: const BackendErrorContext(
          service: BackendService.functions,
          action: 'read follower update allowance',
          resource: _organizersCollectionPath,
        ),
        mapper: mapMissingCallableAsUnavailable,
      );
    } on BackendOperationException catch (error) {
      if (error.code == 'callable-unavailable') return null;
      rethrow;
    }
  }
}

// keepalive: account-free: club post composer and quota streams share one
// Functions-backed repository instance across host panels during a session.
@Riverpod(keepAlive: true)
OrganizerPostsRepository organizerPostsRepository(Ref ref) =>
    OrganizerPostsRepository(
      ref.watch(firebaseFirestoreProvider),
      ref.watch(firebaseFunctionsProvider),
    );

@riverpod
Stream<int> watchOrganizerPostRemainingWeeklyQuota(
  Ref ref,
  String organizerId,
) {
  return ref
      .watch(organizerPostsRepositoryProvider)
      .watchRemainingWeeklyQuota(
        organizerId: organizerId,
        now: ref.watch(appClockProvider).now(),
      );
}

/// How much [organizerId] may still send to followers.
@riverpod
Future<FollowerUpdateAllowance?> followerUpdateAllowance(
  Ref ref,
  String organizerId,
) => ref
    .watch(organizerPostsRepositoryProvider)
    .followerUpdateAllowance(organizerId);

/// The words of [organizerId]'s follower updates by post id.
@riverpod
Stream<Map<String, String>> watchOrganizerPostTexts(
  Ref ref,
  String organizerId,
) => ref.watch(organizerPostsRepositoryProvider).watchPostTexts(organizerId);
