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
/// frame watches this and says that something is missing, once, with one Retry
/// for all of it, so no screen can pass a failure off as "nothing here".
// keepalive: account-free: app-wide UI state, like the notice queue.

@ProviderFor(UnexplainedFailures)
final unexplainedFailuresProvider = UnexplainedFailuresProvider._();

/// Whether something on screen did not load and nothing on screen says so.
///
/// Many screens draw a part they could not read as if it were empty. The app
/// frame watches this and says that something is missing, once, with one Retry
/// for all of it, so no screen can pass a failure off as "nothing here".
// keepalive: account-free: app-wide UI state, like the notice queue.
final class UnexplainedFailuresProvider
    extends $NotifierProvider<UnexplainedFailures, List<Object>> {
  /// Whether something on screen did not load and nothing on screen says so.
  ///
  /// Many screens draw a part they could not read as if it were empty. The app
  /// frame watches this and says that something is missing, once, with one Retry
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
/// frame watches this and says that something is missing, once, with one Retry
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
