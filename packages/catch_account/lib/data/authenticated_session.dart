import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_platform/cache/cache_policy.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'authenticated_session.g.dart';

/// An opaque, uninterrupted authenticated period. UID equality alone cannot
/// restore a review that predates sign-out, an auth failure or account change.
///
/// The period ends when [authenticatedSessionProvider] moves on to another
/// value; reads kept with `ref.retainForSession` are released then.
final class AuthenticatedSession implements CacheSession {
  AuthenticatedSession._(this.uid);
  final String uid;

  var _ended = false;
  final _onEnded = <void Function()>[];

  @override
  void Function() whenEnded(void Function() callback) {
    if (_ended) {
      scheduleMicrotask(callback);
      return () {};
    }
    _onEnded.add(callback);
    return () => _onEnded.remove(callback);
  }

  void _end() {
    if (_ended) return;
    _ended = true;
    final callbacks = [..._onEnded];
    _onEnded.clear();
    for (final callback in callbacks) {
      callback();
    }
  }
}

// keepalive: session-root: one signed-in period; it ends at sign-out, on an
// account change or an auth failure, and session-lifetime reads end with it.
@Riverpod(keepAlive: true)
AsyncValue<AuthenticatedSession> authenticatedSession(Ref ref) {
  final auth = ref.watch(uidProvider);
  if (auth.isLoading) return const AsyncLoading();
  if (auth.hasError) return AsyncError(auth.error!, auth.stackTrace!);
  if (auth case AsyncData(value: final uid?) when uid.isNotEmpty) {
    final session = AuthenticatedSession._(uid);
    ref.onDispose(session._end);
    return AsyncData(session);
  }
  return AsyncError(
    const SignInRequiredException('review host actions'),
    StackTrace.current,
  );
}

/// Reads that belong to the signed-in account.
extension SignedInRef on Ref {
  /// A listener for the signed-in account, started over when it changes.
  ///
  /// It stays loading while sign-in itself is loading, so a screen opened from
  /// a link never says "sign in" to someone who is signed in. It fails with
  /// sign-in's own error when that failed, and with [SignInRequiredException]
  /// naming [action] when nobody is signed in.
  Stream<T> watchSignedIn<T>(
    String action,
    Stream<T> Function(String uid) watchFor,
  ) => switch (watch(uidProvider)) {
    AsyncData(value: final uid?) when uid.isNotEmpty => watchFor(uid),
    AsyncData() => Stream.error(SignInRequiredException(action)),
    AsyncError(:final error, :final stackTrace) => Stream.error(
      error,
      stackTrace,
    ),
    AsyncLoading() => Stream.fromFuture(Completer<T>().future),
  };

  /// One read for the signed-in account, run again when it changes. It treats
  /// sign-in exactly as [watchSignedIn] does.
  Future<T> readSignedIn<T>(
    String action,
    Future<T> Function(String uid) readFor,
  ) => switch (watch(uidProvider)) {
    AsyncData(value: final uid?) when uid.isNotEmpty => readFor(uid),
    AsyncData() => Future.error(SignInRequiredException(action)),
    AsyncError(:final error, :final stackTrace) => Future.error(
      error,
      stackTrace,
    ),
    AsyncLoading() => Completer<T>().future,
  };

  /// The account signed in at this moment, for a command that must check it
  /// still acts for the same person. It starts no rebuild, and is null while
  /// sign-in is loading or has failed, even if someone was signed in before.
  String? readSignedInUid() => switch (read(uidProvider)) {
    AsyncData(:final value) => value,
    _ => null,
  };

  /// The signed-in period at this moment, or null as [readSignedInUid].
  AuthenticatedSession? readSession() =>
      switch (read(authenticatedSessionProvider)) {
        AsyncData(:final value) => value,
        _ => null,
      };
}

/// Session lifetime for per-account state that is not a read: a search box,
/// a selected organizer, a flow's draft, a set of pending references.
extension SessionStateRef on Ref {
  /// Keeps this provider while the signed-in account stays the same, and
  /// starts it over when that period ends: at sign-out, on an account change
  /// or after an auth failure, the provider rebuilds from scratch, so nothing
  /// one account entered reaches the next. A guest's state is kept the same
  /// way while signed out, and a first sign-in keeps what the guest entered,
  /// which belongs to no account.
  void retainForCurrentSession() {
    keepAlive();
    listen(authenticatedSessionProvider, (before, after) {
      final previous = before?.asData?.value;
      if (previous != null && !identical(previous, after.asData?.value)) {
        invalidateSelf();
      }
    });
  }
}
