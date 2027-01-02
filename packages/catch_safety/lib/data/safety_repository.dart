import 'package:catch_account/account.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/firebase/read_limit_policy.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show
        BlockUserCallableRequest,
        ReportUserCallableRequest,
        UnblockUserCallableRequest;
import 'package:catch_safety/domain/blocked_user.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

export 'package:catch_safety/domain/blocked_user.dart';

part 'safety_repository.g.dart';

/// The server's answer before an account deletion is confirmed.
class AccountDeletionPreview {
  const AccountDeletionPreview({
    this.refusal,
    this.closesOrganizers = const [],
  });

  factory AccountDeletionPreview.fromCallableData(Object? data) =>
      switch (data) {
        {
          'refusal': final String? refusal,
          'closesOrganizers': final List<Object?> closes,
        } =>
          AccountDeletionPreview(
            refusal: refusal,
            closesOrganizers: List.unmodifiable(closes.whereType<String>()),
          ),
        _ => throw const FormatException('Invalid account deletion preview.'),
      };

  /// Why the deletion has to wait, in words for the person; null when it can
  /// go ahead.
  final String? refusal;

  /// Names of organizers that lose their last person, and close with it.
  final List<String> closesOrganizers;
}

class SafetyRepository {
  const SafetyRepository(this._db, this._functions, this._auth);

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;

  // ── Read ──────────────────────────────────────────────────────────────────

  Stream<List<BlockedUser>> watchBlockedUsers({required String uid}) =>
      withBackendErrorStream(
        () => _db
            .collection('blocks')
            .where('blockerUserId', isEqualTo: uid)
            .orderBy('createdAt', descending: true)
            .limit(ReadLimitPolicy.boundedWorkingSet)
            .snapshots()
            .map(
              (snap) => snap.docs
                  .map((doc) => BlockedUser.fromFirestore(doc.data()))
                  .toList(),
            ),
        context: const BackendErrorContext(
          service: BackendService.firestore,
          action: 'watch blocked users',
          resource: 'blocks',
        ),
      );

  // ── Write ─────────────────────────────────────────────────────────────────

  Future<void> blockUser({
    required String targetUserId,
    String source = 'profile',
  }) => withBackendErrorContext(
    () => _functions
        .httpsCallable('blockUser')
        .call(
          BlockUserCallableRequest(
            targetUserId: targetUserId,
            source: source,
          ).toJson(),
        ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'block user',
      resource: 'blocks',
    ),
  );

  Future<void> unblockUser({required String targetUserId}) =>
      withBackendErrorContext(
        () => _functions
            .httpsCallable('unblockUser')
            .call(
              UnblockUserCallableRequest(targetUserId: targetUserId).toJson(),
            ),
        context: const BackendErrorContext(
          service: BackendService.functions,
          action: 'unblock user',
          resource: 'blocks',
        ),
      );

  Future<void> reportUser({
    required String targetUserId,
    String source = 'profile',
    String? reasonCode,
    String? contextId,
    String? notes,
  }) => withBackendErrorContext(
    () => _functions
        .httpsCallable('reportUser')
        .call(
          ReportUserCallableRequest(
            targetUserId: targetUserId,
            source: source,
            reasonCode: reasonCode,
            contextId: contextId,
            notes: notes,
          ).toJson(),
        ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'report user',
      resource: 'reports',
    ),
  );

  /// What deleting this account means for the organizers it owns, asked before
  /// the person confirms. Null from a server that cannot say it beforehand.
  Future<AccountDeletionPreview?> previewAccountDeletion() async {
    try {
      return await withBackendErrorContext(
        () async => AccountDeletionPreview.fromCallableData(
          (await _functions
                  .httpsCallable('previewAccountDeletion')
                  .call<Object?>())
              .data,
        ),
        context: const BackendErrorContext(
          service: BackendService.functions,
          action: 'preview account deletion',
          resource: 'organizers',
        ),
        mapper: mapMissingCallableAsUnavailable,
      );
    } on AppException catch (error) {
      if (error.code == 'callable-unavailable') return null;
      rethrow;
    }
  }

  Future<void> requestAccountDeletion() => withBackendErrorContext(
    () async {
      await _functions.httpsCallable('requestAccountDeletion').call<void>();
      await _auth.signOut();
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'request account deletion',
      resource: 'users',
    ),
  );
}

@riverpod
SafetyRepository safetyRepository(Ref ref) => SafetyRepository(
  ref.watch(firebaseFirestoreProvider),
  ref.watch(firebaseFunctionsProvider),
  ref.watch(firebaseAuthProvider),
);

@riverpod
Stream<List<BlockedUser>> watchBlockedUsers(Ref ref) {
  final uidAsync = ref.watch(uidProvider);
  return switch (uidAsync) {
    AsyncData(:final value) =>
      value == null
          ? const Stream<List<BlockedUser>>.empty()
          : ref.watch(safetyRepositoryProvider).watchBlockedUsers(uid: value),
    AsyncError(:final error, :final stackTrace) =>
      Stream<List<BlockedUser>>.error(error, stackTrace),
    _ => const Stream<List<BlockedUser>>.empty(),
  };
}
