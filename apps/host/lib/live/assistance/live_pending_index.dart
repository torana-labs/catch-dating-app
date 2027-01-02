import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

/// The decisions of one kind that still wait for a confirmed answer. It only
/// helps to find them: a server page may leave out a row whose change was
/// saved without confirmation. Each decision's own controller keeps the change
/// and its retry. The index outlives closed sheets and ends with the sign-in.
mixin LivePendingIndex<K> on AnyNotifier<Set<K>, Set<K>> {
  AuthenticatedSession? _account;

  /// The first state of every build.
  @protected
  Set<K> start() {
    ref.retainForCurrentSession();
    final auth = catchAsyncStateFromAsyncValue(
      ref.watch(authenticatedSessionProvider),
    );
    _account = auth.isSettledData ? auth.value : null;
    return const {};
  }

  void retain(K key, AuthenticatedSession account) {
    if (!identical(_account, account)) return;
    state = Set.unmodifiable({...state, key});
  }

  void release(K key, AuthenticatedSession? account) {
    if (!identical(_account, account) || !state.contains(key)) return;
    state = Set.unmodifiable({...state}..remove(key));
  }
}
