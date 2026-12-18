// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'your_plans_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Your plans for [uid] as of [now].
///
/// Bookings and saves are listeners on the guest's own event cards. The
/// nights-out count is a quiet extra: while it loads or fails, the screen
/// shows without it.

@ProviderFor(yourPlansState)
final yourPlansStateProvider = YourPlansStateFamily._();

/// Your plans for [uid] as of [now].
///
/// Bookings and saves are listeners on the guest's own event cards. The
/// nights-out count is a quiet extra: while it loads or fails, the screen
/// shows without it.

final class YourPlansStateProvider
    extends $FunctionalProvider<YourPlansState, YourPlansState, YourPlansState>
    with $Provider<YourPlansState> {
  /// Your plans for [uid] as of [now].
  ///
  /// Bookings and saves are listeners on the guest's own event cards. The
  /// nights-out count is a quiet extra: while it loads or fails, the screen
  /// shows without it.
  YourPlansStateProvider._({
    required YourPlansStateFamily super.from,
    required ({String uid, DateTime now}) super.argument,
  }) : super(
         retry: null,
         name: r'yourPlansStateProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$yourPlansStateHash();

  @override
  String toString() {
    return r'yourPlansStateProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<YourPlansState> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  YourPlansState create(Ref ref) {
    final argument = this.argument as ({String uid, DateTime now});
    return yourPlansState(ref, uid: argument.uid, now: argument.now);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(YourPlansState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<YourPlansState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is YourPlansStateProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$yourPlansStateHash() => r'e4279b78e17cfe8c9312d1b2bb0420c8e063fb63';

/// Your plans for [uid] as of [now].
///
/// Bookings and saves are listeners on the guest's own event cards. The
/// nights-out count is a quiet extra: while it loads or fails, the screen
/// shows without it.

final class YourPlansStateFamily extends $Family
    with
        $FunctionalFamilyOverride<
          YourPlansState,
          ({String uid, DateTime now})
        > {
  YourPlansStateFamily._()
    : super(
        retry: null,
        name: r'yourPlansStateProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Your plans for [uid] as of [now].
  ///
  /// Bookings and saves are listeners on the guest's own event cards. The
  /// nights-out count is a quiet extra: while it loads or fails, the screen
  /// shows without it.

  YourPlansStateProvider call({required String uid, required DateTime now}) =>
      YourPlansStateProvider._(argument: (uid: uid, now: now), from: this);

  @override
  String toString() => r'yourPlansStateProvider';
}
