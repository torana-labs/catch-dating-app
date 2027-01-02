import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

/// Throws [changed] unless [expected] is still signed in, without a break.
void requireLiveAccount(
  Ref ref,
  AuthenticatedSession expected,
  AppException changed,
) {
  if (!ref.mounted) throw changed;
  final auth = catchAsyncStateFromAsyncValue(
    ref.read(authenticatedSessionProvider),
  );
  if (!auth.isSettledData || !identical(auth.value, expected)) throw changed;
}

AsyncValue<S> _settled<V, S>(
  AsyncValue<V> value,
  AsyncValue<S> Function(V value) data,
) => value.when(
  skipLoadingOnRefresh: false,
  skipLoadingOnReload: false,
  skipError: false,
  loading: () => const AsyncLoading(),
  error: AsyncError.new,
  data: data,
);

/// What a route shows of a read that belongs to the signed-in account. Data
/// of an earlier sign-in, or from before a reload, is never shown.
///
/// The read is listened to, not watched: a rebuild for each delivery would
/// leave and join it again, and a staff board is fetched on every return.
mixin LiveAccountRead<S> on AnyNotifier<AsyncValue<S>, AsyncValue<S>> {
  ProviderBase<AsyncValue<S>> readFor(AuthenticatedSession account);

  /// The first state of every build.
  @protected
  AsyncValue<S> start() => _settled(ref.watch(authenticatedSessionProvider), (
    account,
  ) {
    AsyncValue<S> shown(AsyncValue<S> read) => _settled(read, AsyncData.new);
    final read = ref.listen(readFor(account), (_, next) => state = shown(next));
    return shown(read.read());
  });

  /// A listener delivers every change by itself, so a reload restarts it only
  /// after it ended in an error. A single fetch is always asked again.
  @protected
  bool get isListener => true;

  void reload() => reloadAccountRead(ref, readFor, onlyFailed: isListener);
}

/// Reads again for the signed-in account; see [LiveAccountRead.isListener].
void reloadAccountRead(
  Ref ref,
  ProviderBase<AsyncValue<Object?>> Function(AuthenticatedSession account)
  read, {
  bool onlyFailed = true,
}) {
  final auth = catchAsyncStateFromAsyncValue(
    ref.read(authenticatedSessionProvider),
  );
  if (!auth.isSettledData || auth.value == null) return;
  final provider = read(auth.value!);
  if (!onlyFailed || ref.read(provider).hasError) ref.invalidate(provider);
}

/// A listened view for one sign-in period. Each delivery is a new review and
/// retires the previous one, so a decision built on an older snapshot asks
/// for a fresh review instead of being replaced in the background.
Stream<S> watchLiveReviews<V, S extends LiveViewReview<V>>(
  Ref ref,
  AuthenticatedSession account, {
  required AppException sessionChanged,
  required Stream<V> Function() views,
  required bool Function(V view) matches,
  required String foreign,
  required S Function(AuthenticatedSession account, V view) review,
}) {
  ref.watch(authenticatedSessionProvider);
  requireLiveAccount(ref, account, sessionChanged);
  S? latest;
  ref.onDispose(() => latest?.retire());
  return views().map((view) {
    requireLiveAccount(ref, account, sessionChanged);
    if (!matches(view)) throw FormatException(foreign);
    latest?.retire();
    return latest = review(account, view);
  });
}
