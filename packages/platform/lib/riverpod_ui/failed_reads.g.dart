// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'failed_reads.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether something on screen did not load and nothing on screen says so.
///
/// Many screens draw a part they could not read as if it were empty. The app
/// frame says that something is missing, once, with one Retry
/// for all of it, so no screen can pass a failure off as "nothing here".
// keepalive: account-free: app-wide UI state, like the notice queue.

@ProviderFor(UnexplainedFailures)
final unexplainedFailuresProvider = UnexplainedFailuresProvider._();

/// Whether something on screen did not load and nothing on screen says so.
///
/// Many screens draw a part they could not read as if it were empty. The app
/// frame says that something is missing, once, with one Retry
/// for all of it, so no screen can pass a failure off as "nothing here".
// keepalive: account-free: app-wide UI state, like the notice queue.
final class UnexplainedFailuresProvider
    extends $NotifierProvider<UnexplainedFailures, List<Object>> {
  /// Whether something on screen did not load and nothing on screen says so.
  ///
  /// Many screens draw a part they could not read as if it were empty. The app
  /// frame says that something is missing, once, with one Retry
  /// for all of it, so no screen can pass a failure off as "nothing here".
  // keepalive: account-free: app-wide UI state, like the notice queue.
  UnexplainedFailuresProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'unexplainedFailuresProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$unexplainedFailuresHash();

  @$internal
  @override
  UnexplainedFailures create() => UnexplainedFailures();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<Object> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<Object>>(value),
    );
  }
}

String _$unexplainedFailuresHash() =>
    r'52ef9494557b0116211ef7374af08b12c9cbf8d5';

/// Whether something on screen did not load and nothing on screen says so.
///
/// Many screens draw a part they could not read as if it were empty. The app
/// frame says that something is missing, once, with one Retry
/// for all of it, so no screen can pass a failure off as "nothing here".
// keepalive: account-free: app-wide UI state, like the notice queue.

abstract class _$UnexplainedFailures extends $Notifier<List<Object>> {
  List<Object> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<List<Object>, List<Object>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<List<Object>, List<Object>>,
              List<Object>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Whether a piece on screen shows a failed read, in the app's words or in the
/// screen's own. `CatchNoticeOverlay` hears it from the pieces.
// keepalive: account-free: app-wide UI state, like the notice queue.

@ProviderFor(FailureOnScreen)
final failureOnScreenProvider = FailureOnScreenProvider._();

/// Whether a piece on screen shows a failed read, in the app's words or in the
/// screen's own. `CatchNoticeOverlay` hears it from the pieces.
// keepalive: account-free: app-wide UI state, like the notice queue.
final class FailureOnScreenProvider
    extends $NotifierProvider<FailureOnScreen, bool> {
  /// Whether a piece on screen shows a failed read, in the app's words or in the
  /// screen's own. `CatchNoticeOverlay` hears it from the pieces.
  // keepalive: account-free: app-wide UI state, like the notice queue.
  FailureOnScreenProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'failureOnScreenProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$failureOnScreenHash();

  @$internal
  @override
  FailureOnScreen create() => FailureOnScreen();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$failureOnScreenHash() => r'1d663c905b31d3ef9a7451655b7b0a5a7bf0ca66';

/// Whether a piece on screen shows a failed read, in the app's words or in the
/// screen's own. `CatchNoticeOverlay` hears it from the pieces.
// keepalive: account-free: app-wide UI state, like the notice queue.

abstract class _$FailureOnScreen extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Whether the app's frame has to say that something did not load: a read
/// failed, and nothing on screen shows it.
// keepalive: account-free: app-wide UI state, like the notice queue.

@ProviderFor(frameSaysIncomplete)
final frameSaysIncompleteProvider = FrameSaysIncompleteProvider._();

/// Whether the app's frame has to say that something did not load: a read
/// failed, and nothing on screen shows it.
// keepalive: account-free: app-wide UI state, like the notice queue.

final class FrameSaysIncompleteProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the app's frame has to say that something did not load: a read
  /// failed, and nothing on screen shows it.
  // keepalive: account-free: app-wide UI state, like the notice queue.
  FrameSaysIncompleteProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'frameSaysIncompleteProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$frameSaysIncompleteHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return frameSaysIncomplete(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$frameSaysIncompleteHash() =>
    r'3d60f46f54c64c6ba18628a431bf8d9137b9fd3b';
