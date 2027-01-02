import 'dart:convert';
import 'dart:math';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_organizers/data/organizer_name_lookup.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:catch_safety/data/messaging_permission_repository.dart';
import 'package:catch_safety/domain/messaging_permission.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'messaging_permissions_controller.g.dart';

class MessagingPermissionsState {
  const MessagingPermissionsState({
    required this.uid,
    required this.page,
    this.loadingMore = false,
    this.pendingKeys = const {},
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

  /// The senders and single purposes being stopped, one after the other; see
  /// [keyFor].
  final Set<String> pendingKeys;
  final Object? error;

  /// What the [error] is about; null when more senders did not load.
  final String? failedKey;

  MessagingPermissionsState _with({
    MessagingPermissionPage? page,
    bool? loadingMore,
    Set<String>? pendingKeys,
    Object? error,
    String? failedKey,
  }) => MessagingPermissionsState(
    uid: uid,
    page: page ?? this.page,
    loadingMore: loadingMore ?? this.loadingMore,
    pendingKeys: pendingKeys ?? this.pendingKeys,
    error: error,
    failedKey: failedKey,
  );

  static String keyFor(
    MessagingPermission permission, [
    MessagingPermissionPurpose? purpose,
  ]) => purpose == null ? permission.key : '${permission.key}:${purpose.name}';
}

@riverpod
class MessagingPermissionsController extends _$MessagingPermissionsController {
  int _generation = 0;
  final _requests = <String, String>{};
  final _writes = WritesInTurn<void>();

  /// The senders and purposes being stopped for the guest signed in now.
  var _pending = <String>{};
  String? _uid;

  /// A stop that failed since the permissions were last read.
  ({String key, Object error})? _failure;

  /// How many stops are not answered yet, and what ends keeping this alive
  /// for them.
  int _waiting = 0;
  void Function()? _letGo;

  @override
  Future<MessagingPermissionsState> build() async {
    _generation++;
    _requests.clear();
    _failure = null;
    // Reading again lets go of what kept this alive for a stop that waits.
    _letGo = _waiting > 0 ? ref.keepAlive().close : null;
    final uid = await ref.watch(uidProvider.future);
    if (uid == null) {
      throw const SignInRequiredException('manage WhatsApp permissions');
    }
    if (uid != _uid) {
      _uid = uid;
      _pending = {};
    }
    final page = await ref
        .watch(messagingPermissionRepositoryProvider)
        .list(uid);
    final named = await _named(page);
    // What was asked for before reading again still goes on, and says so.
    return MessagingPermissionsState(
      uid: uid,
      page: named,
      pendingKeys: {..._pending},
      error: _failure?.error,
      failedKey: _failure?.key,
    );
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
    if (current == null ||
        current.loadingMore ||
        current.page.nextCursor == null) {
      return;
    }
    final generation = _generation;
    final uid = requireSignedInUid(ref, action: 'manage WhatsApp permissions');
    if (uid != current.uid) return;
    state = AsyncData(current._with(loadingMore: true));
    try {
      final next = await _named(
        await ref
            .read(messagingPermissionRepositoryProvider)
            .list(uid, cursor: current.page.nextCursor),
      );
      if (!_isCurrent(uid, generation)) return;
      // Something may have been stopped meanwhile.
      final now = state.requireValue;
      final rows = {
        for (final row in next.organizers) row.key: row,
        for (final row in now.page.organizers) row.key: row,
      };
      final order = {
        for (final row in now.page.organizers) row.key,
        for (final row in next.organizers) row.key,
      };
      state = AsyncData(
        now._with(
          loadingMore: false,
          // A stop that failed meanwhile still says so.
          error: now.error,
          failedKey: now.failedKey,
          page: MessagingPermissionPage(
            // The newer of the two: what was stopped meanwhile, or what came.
            catchPermission:
                identical(
                  now.page.catchPermission,
                  current.page.catchPermission,
                )
                ? next.catchPermission
                : now.page.catchPermission,
            organizers: [for (final key in order) rows[key]!],
            nextCursor: next.nextCursor,
          ),
        ),
      );
    } on Object catch (error) {
      if (_isCurrent(uid, generation)) {
        state = AsyncData(
          state.requireValue._with(loadingMore: false, error: error),
        );
      }
    }
  }

  /// Stops a sender, or one [purpose] of theirs. Asked while another is being
  /// stopped, it waits for its turn, and is sent even when the page was left
  /// or read again meanwhile.
  Future<void> withdraw(
    String reviewedUid,
    MessagingPermission permission, {
    MessagingPermissionPurpose? purpose,
  }) async {
    final current = state.asData?.value;
    final pendingKey = MessagingPermissionsState.keyFor(permission, purpose);
    if (current == null || current.pendingKeys.contains(pendingKey)) return;
    final uid = requireSignedInUid(ref, action: 'stop WhatsApp updates');
    if (uid != reviewedUid || uid != current.uid) return;
    if (!_stillAllows(current.page, permission, purpose)) return;
    final repository = ref.read(messagingPermissionRepositoryProvider);
    final pending = _pending..add(pendingKey);
    state = AsyncData(current._with(pendingKeys: {...pending}));
    _waiting++;
    _letGo ??= ref.keepAlive().close;
    Object? failure;
    try {
      await _writes.run(
        () => _withdraw(repository, uid, permission, purpose),
        action: (uid, pendingKey),
      );
    } on Object catch (error) {
      failure = error;
    }
    pending.remove(pendingKey);
    if (ref.mounted && ref.read(uidProvider).asData?.value == uid) {
      // Said after reading again, when that is what goes on now.
      if (failure != null) _failure = (key: pendingKey, error: failure);
      if (state.asData?.value case final now?) {
        state = AsyncData(
          now._with(
            pendingKeys: {...pending},
            error: failure ?? now.error,
            failedKey: failure == null ? now.failedKey : pendingKey,
          ),
        );
      }
    }
    if (--_waiting == 0) {
      _letGo?.call();
      _letGo = null;
    }
  }

  /// Whether [permission] is what the guest saw, and there is something to
  /// stop. Stopping the sender stops each purpose with it.
  bool _stillAllows(
    MessagingPermissionPage page,
    MessagingPermission permission,
    MessagingPermissionPurpose? purpose,
  ) {
    final row = page.permission(permission.key);
    if (row == null) return false;
    return purpose == null
        ? row.receiptId == permission.receiptId &&
              row.effectiveStatus != MessagingPermissionStatus.optedOut
        : row.purposes[purpose]?.receiptId ==
                  permission.purposes[purpose]?.receiptId &&
              row.purposes[purpose]?.status ==
                  MessagingPermissionStatus.optedIn;
  }

  Future<void> _withdraw(
    MessagingPermissionRepository repository,
    String uid,
    MessagingPermission permission,
    MessagingPermissionPurpose? purpose,
  ) async {
    // Nothing is sent for someone who signed out or changed accounts.
    if (!ref.mounted || ref.read(uidProvider).asData?.value != uid) return;
    // What the one before changed: the whole sender, or one of its purposes.
    // A page read again meanwhile shows what the server has now.
    final row =
        state.asData?.value.page.permission(permission.key) ?? permission;
    if ((purpose == null
        ? row.effectiveStatus == MessagingPermissionStatus.optedOut
        : row.purposes[purpose]?.status != MessagingPermissionStatus.optedIn)) {
      return;
    }
    final key = jsonEncode([
      uid,
      row.key,
      purpose?.name,
      purpose == null ? row.receiptId : row.purposes[purpose]?.receiptId,
    ]);
    final requestId = _requests.putIfAbsent(
      key,
      () => base64Url.encode(
        List.generate(24, (_) => Random.secure().nextInt(256)),
      ),
    );
    final saved = await repository.withdraw(row, requestId, purpose: purpose);
    _requests.remove(key);
    if (!ref.mounted || ref.read(uidProvider).asData?.value != uid) return;
    final now = state.asData?.value;
    if (now == null) {
      // The page is being read again, and may have asked before this one.
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(
      now._with(
        page: now.page.replacing(saved),
        error: now.error,
        failedKey: now.failedKey,
      ),
    );
  }
}
