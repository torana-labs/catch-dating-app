import 'dart:convert';
import 'dart:math';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_organizers/data/organizer_name_lookup.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_safety/data/messaging_permission_repository.dart';
import 'package:catch_safety/domain/messaging_permission.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'messaging_permissions_controller.g.dart';

class MessagingPermissionsState {
  const MessagingPermissionsState({
    required this.uid,
    required this.page,
    this.loadingMore = false,
    this.pendingKey,
    this.error,
    this.failedKey,
  });

  /// Two senders with one purpose each, whose shape the page loads in.
  static final sample = MessagingPermissionsState(
    uid: '',
    page: MessagingPermissionPage(
      catchPermission: _samplePermission(null),
      organizers: [_samplePermission('sample')],
      nextCursor: null,
    ),
  );

  static MessagingPermission _samplePermission(String? organizerId) =>
      MessagingPermission(
        organizerId: organizerId,
        organizerName: organizerId,
        status: MessagingPermissionStatus.optedIn,
        receiptId: null,
        purposes: const {
          MessagingPermissionPurpose.marketing: MessagingPurposeDecision(
            status: MessagingPermissionStatus.optedIn,
            receiptId: null,
          ),
        },
      );

  final String uid;
  final MessagingPermissionPage page;
  final bool loadingMore;

  /// The sender or the one purpose that is being stopped; see [keyFor].
  final String? pendingKey;
  final Object? error;

  /// What the [error] is about; null when more senders did not load.
  final String? failedKey;
  bool get busy => loadingMore || pendingKey != null;

  static String keyFor(
    MessagingPermission permission, [
    MessagingPermissionPurpose? purpose,
  ]) => purpose == null ? permission.key : '${permission.key}:${purpose.name}';
}

@riverpod
class MessagingPermissionsController extends _$MessagingPermissionsController {
  int _generation = 0;
  final _requests = <String, String>{};
  @override
  Future<MessagingPermissionsState> build() async {
    _generation++;
    _requests.clear();
    final uid = await ref.watch(uidProvider.future);
    if (uid == null) {
      throw const SignInRequiredException('manage WhatsApp permissions');
    }
    final page = await ref
        .watch(messagingPermissionRepositoryProvider)
        .list(uid);
    return MessagingPermissionsState(uid: uid, page: await _named(page));
  }

  /// Names each organizer row from the public organizer lookup. A deleted
  /// or hidden organizer stays unnamed, as the settings callable left it.
  Future<MessagingPermissionPage> _named(MessagingPermissionPage page) async {
    if (page.organizers.isEmpty) return page;
    Map<String, String> names;
    try {
      names = await ref.read(
        organizerNameLookupProvider(
          OrganizerNameLookupQuery(
            page.organizers.map((row) => row.organizerId).nonNulls,
          ),
        ).future,
      );
    } on Object {
      names = const {};
    }
    return MessagingPermissionPage(
      catchPermission: page.catchPermission,
      organizers: [
        for (final row in page.organizers)
          MessagingPermission(
            organizerId: row.organizerId,
            organizerName: names[row.organizerId],
            status: row.status,
            receiptId: row.receiptId,
            purposes: row.purposes,
          ),
      ],
      nextCursor: page.nextCursor,
    );
  }

  bool _isCurrent(String uid, int generation) =>
      ref.mounted &&
      generation == _generation &&
      ref.read(uidProvider).asData?.value == uid;

  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || current.busy || current.page.nextCursor == null) {
      return;
    }
    final generation = _generation;
    final uid = requireSignedInUid(ref, action: 'manage WhatsApp permissions');
    if (uid != current.uid) return;
    state = AsyncData(
      MessagingPermissionsState(
        uid: uid,
        page: current.page,
        loadingMore: true,
      ),
    );
    try {
      final next = await _named(
        await ref
            .read(messagingPermissionRepositoryProvider)
            .list(uid, cursor: current.page.nextCursor),
      );
      if (!_isCurrent(uid, generation)) return;
      final rows = {
        for (final row in current.page.organizers) row.key: row,
        for (final row in next.organizers) row.key: row,
      };
      state = AsyncData(
        MessagingPermissionsState(
          uid: uid,
          page: MessagingPermissionPage(
            catchPermission: next.catchPermission,
            organizers: rows.values,
            nextCursor: next.nextCursor,
          ),
        ),
      );
    } on Object catch (error) {
      if (_isCurrent(uid, generation)) {
        state = AsyncData(
          MessagingPermissionsState(uid: uid, page: current.page, error: error),
        );
      }
    }
  }

  Future<void> withdraw(
    String reviewedUid,
    MessagingPermission permission, {
    MessagingPermissionPurpose? purpose,
  }) async {
    final current = state.asData?.value;
    if (current == null || current.busy) return;
    final uid = requireSignedInUid(ref, action: 'stop WhatsApp updates');
    if (uid != reviewedUid || uid != current.uid) return;
    final row = current.page.permission(permission.key);
    if (row == null ||
        row.receiptId != permission.receiptId ||
        (purpose == null &&
            row.effectiveStatus == MessagingPermissionStatus.optedOut) ||
        (purpose != null &&
            (row.purposes[purpose]?.receiptId !=
                    permission.purposes[purpose]?.receiptId ||
                row.purposes[purpose]?.status !=
                    MessagingPermissionStatus.optedIn))) {
      return;
    }
    final generation = _generation;
    final key = jsonEncode([
      uid,
      permission.key,
      purpose?.name,
      purpose == null
          ? permission.receiptId
          : permission.purposes[purpose]?.receiptId,
    ]);
    final requestId = _requests.putIfAbsent(
      key,
      () => base64Url.encode(
        List.generate(24, (_) => Random.secure().nextInt(256)),
      ),
    );
    state = AsyncData(
      MessagingPermissionsState(
        uid: uid,
        page: current.page,
        pendingKey: MessagingPermissionsState.keyFor(permission, purpose),
      ),
    );
    try {
      final saved = await ref
          .read(messagingPermissionRepositoryProvider)
          .withdraw(permission, requestId, purpose: purpose);
      if (!_isCurrent(uid, generation)) return;
      _requests.remove(key);
      state = AsyncData(
        MessagingPermissionsState(
          uid: uid,
          page: current.page.replacing(saved),
        ),
      );
    } on Object catch (error) {
      if (_isCurrent(uid, generation)) {
        state = AsyncData(
          MessagingPermissionsState(
            uid: uid,
            page: current.page,
            error: error,
            failedKey: MessagingPermissionsState.keyFor(permission, purpose),
          ),
        );
      }
    }
  }
}
