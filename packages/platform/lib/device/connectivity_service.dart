import 'package:catch_platform/errors/app_exception.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'connectivity_service.g.dart';

// keepalive: account-free: connectivity is an app-wide stream shared by
// retry/error surfaces.
@Riverpod(keepAlive: true)
Stream<List<ConnectivityResult>> appConnectivity(Ref ref) =>
    Connectivity().onConnectivityChanged;

// keepalive: account-free: offline status derives from the shared connectivity
// stream and should not reset while navigating between error surfaces.
@Riverpod(keepAlive: true)
bool isObviouslyOffline(Ref ref) {
  return switch (ref.watch(appConnectivityProvider)) {
    AsyncData(:final value) => connectivityResultsAreOffline(value),
    // Not known, so not obviously offline.
    _ => false,
  };
}

bool connectivityResultsAreOffline(List<ConnectivityResult> results) {
  return results.isEmpty ||
      results.every((result) => result == ConnectivityResult.none);
}

/// @internal The error tests and the gallery show for no connection.
NetworkException obviousOfflineException({BackendErrorContext? context}) {
  return NetworkException(
    'offline',
    'No internet connection. Connect to the internet and try again.',
    context: context,
  );
}
