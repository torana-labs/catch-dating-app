import 'dart:async';
import 'dart:math';

import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

/// Whether the server settled [error]: nothing was saved and the same request
/// would fail again. Any other failure may hide a write that did happen.
bool isLiveWriteRefusal(Object error) =>
    error is AppException &&
    const {
      'aborted',
      'permission-denied',
      'unauthenticated',
      'sign-in-required',
      'session-changed',
      'failed-precondition',
      'not-found',
      'invalid-argument',
      'callable-unavailable',
    }.contains(error.code);

/// A new id for one request. The server uses it to recognize a repeat.
String newLiveWriteId(String prefix) {
  final random = Random.secure();
  return prefix +
      List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
}

/// The one change a live controller may have on its way, and the sign-in it
/// belongs to. Until the server has settled that change, the controller stays
/// alive without its sheet and no other change can start. A sign-out or
/// another account drops it all.
final class LiveWrite<C extends Object, T extends Object> {
  LiveWrite({required this.sessionChanged, this.onHeld, this.onSettled});

  final AppException sessionChanged;

  /// Called when a change is first held, and when it is settled, so that an
  /// index can lead back to it. A sign-out empties the index by itself.
  final void Function(AuthenticatedSession account)? onHeld;
  final void Function(AuthenticatedSession? account)? onSettled;

  late Ref _ref;
  int _epoch = 0;
  AuthenticatedSession? _account;
  Future<T>? _running;
  C? _pending;
  void Function()? _release;

  /// The change without a confirmed answer.
  C? get pending => _pending;
  Future<T>? get running => _running;
  bool get isBusy => _pending != null || _running != null;

  /// Who the controller belongs to now.
  AuthenticatedSession? get account => _account;

  /// Changes whenever the sign-in does, also back to the same account.
  int get epoch => _epoch;

  /// Starts over for the sign-in of this build. Returns why there is none.
  Object? bind(Ref ref) {
    _ref = ref;
    final auth = ref.watch(authenticatedSessionProvider);
    final state = catchAsyncStateFromAsyncValue(auth);
    _drop();
    ref.onDispose(_drop);
    if (!state.isSettledData || state.value == null) {
      return state.error ?? sessionChanged;
    }
    _account = state.value;
    return null;
  }

  /// Whether [account] is still signed in, without a break since [epoch].
  bool isCurrent(AuthenticatedSession account, [int? epoch]) {
    if (!_ref.mounted ||
        (epoch ?? _epoch) != _epoch ||
        !identical(_account, account)) {
      return false;
    }
    final auth = catchAsyncStateFromAsyncValue(
      _ref.read(authenticatedSessionProvider),
    );
    return auth.isSettledData && identical(auth.value, account);
  }

  /// Sends [change]. [started], [saved] and [failed] publish the state; the
  /// last two run only while the same sign-in lasts.
  Future<T> run(
    AuthenticatedSession account,
    C change, {
    required Future<T> Function() send,
    required void Function(T result) check,
    required void Function() started,
    required void Function(T result) saved,
    required void Function(Object error, {required bool refused}) failed,
  }) {
    final epoch = _epoch;
    final completion = Completer<T>();
    final tracked = completion.future;
    _running = tracked;
    _pending = change;
    _hold(account);
    started();

    Future<T> apply() async {
      try {
        if (!isCurrent(account, epoch)) throw sessionChanged;
        final result = await send();
        if (!isCurrent(account, epoch)) throw sessionChanged;
        check(result);
        _settle();
        saved(result);
        return result;
      } catch (error) {
        // An earlier sign-in's failure is no longer anybody's.
        if (!isCurrent(account, epoch)) throw sessionChanged;
        final refused = isLiveWriteRefusal(error);
        if (refused) _settle();
        // What [failed] publishes can be acted on before this stack unwinds.
        _running = null;
        failed(error, refused: refused);
        rethrow;
      } finally {
        if (identical(_running, tracked)) _running = null;
      }
    }

    completion.complete(apply());
    return tracked;
  }

  void _hold(AuthenticatedSession account) {
    if (_release != null) return;
    final lease = _ref.keepAlive();
    onHeld?.call(account);
    // A kept-alive controller can have paused dependencies. This temporary
    // strong subscription sees a sign-out or another account all the same.
    final auth = _ref.container.listen(authenticatedSessionProvider, (_, next) {
      if (next.isLoading ||
          next.hasError ||
          !identical(next.asData?.value, account)) {
        _drop();
        if (_ref.mounted) _ref.invalidateSelf();
      }
    });
    _release = () {
      auth.close();
      lease.close();
    };
  }

  void _settle() {
    if (_pending != null && _ref.mounted) onSettled?.call(_account);
    _running = null;
    _letGo();
  }

  void _drop() {
    _epoch++;
    _account = null;
    _running = null;
    _letGo();
  }

  void _letGo() {
    _pending = null;
    final release = _release;
    _release = null;
    release?.call();
  }
}
