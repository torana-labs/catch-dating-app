import 'dart:async';

import 'package:catch_platform/errors/app_exception.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Whether the rules refused this read, before or after the error is wrapped
/// for people. The rules answer the same way for a record that is gone, so a
/// screen opened from a link says it is unavailable, not to try again.
bool isPermissionDenied(Object error) =>
    (error is FirebaseException && error.code == 'permission-denied') ||
    (error is AppException && error.code == 'backend-permission-denied');

/// Listens to [primary]; if rules deny it, switches to [fallback] once.
///
/// A canonical document readable only by its owner's team (organizers,
/// events) pairs with a public copy anyone may read; the fallback reads the
/// copy, so call sites never need to know whether the reader is on the team.
/// Any other error, or an error from the fallback, is forwarded.
///
/// Offline there is no server to refuse the primary: Firestore answers with
/// whatever the device saved, which is nothing for a reader who was always
/// refused. [nothingSaved] recognizes that answer; the fallback's saved copy
/// is shown meanwhile, until the server answers for the primary.
Stream<T> watchWithPermissionFallback<T>({
  required Stream<T> Function() primary,
  required Stream<T> Function() fallback,
  bool Function(T value)? nothingSaved,
}) => Stream.multi((controller) {
  StreamSubscription<T>? primarySubscription;
  StreamSubscription<T>? fallbackSubscription;
  var primaryDone = false;
  var fallbackDone = false;
  void closeWhenDone() {
    if (primaryDone && (fallbackSubscription == null || fallbackDone)) {
      controller.closeSync();
    }
  }

  void openFallback() {
    if (fallbackSubscription != null) return;
    fallbackDone = false;
    fallbackSubscription = fallback().listen(
      controller.addSync,
      onError: controller.addErrorSync,
      onDone: () {
        fallbackDone = true;
        closeWhenDone();
      },
    );
  }

  primarySubscription = primary().listen(
    (value) {
      if (nothingSaved?.call(value) ?? false) return openFallback();
      unawaited(fallbackSubscription?.cancel());
      fallbackSubscription = null;
      controller.addSync(value);
    },
    onError: (Object error, StackTrace stackTrace) {
      if (!isPermissionDenied(error)) {
        return controller.addErrorSync(error, stackTrace);
      }
      primaryDone = true;
      unawaited(primarySubscription?.cancel());
      openFallback();
    },
    onDone: () {
      primaryDone = true;
      closeWhenDone();
    },
  );
  controller
    ..onPause = () {
      primarySubscription?.pause();
      fallbackSubscription?.pause();
    }
    ..onResume = () {
      primarySubscription?.resume();
      fallbackSubscription?.resume();
    }
    ..onCancel = () => Future.wait([
      ?primarySubscription?.cancel(),
      ?fallbackSubscription?.cancel(),
    ]);
});

/// Reads [primary]; if rules deny it, reads [fallback] instead.
Future<T> fetchWithPermissionFallback<T>({
  required Future<T> Function() primary,
  required Future<T> Function() fallback,
}) async {
  try {
    return await primary();
  } on Object catch (error) {
    if (!isPermissionDenied(error)) rethrow;
    return fallback();
  }
}
