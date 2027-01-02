// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pile_failure_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The last move on [list] that failed, such as one form's or one event's. It
/// stays over the person it is about until the next move.

@ProviderFor(HostPileFailureController)
final hostPileFailureControllerProvider = HostPileFailureControllerFamily._();

/// The last move on [list] that failed, such as one form's or one event's. It
/// stays over the person it is about until the next move.
final class HostPileFailureControllerProvider
    extends $NotifierProvider<HostPileFailureController, HostPileFailure?> {
  /// The last move on [list] that failed, such as one form's or one event's. It
  /// stays over the person it is about until the next move.
  HostPileFailureControllerProvider._({
    required HostPileFailureControllerFamily super.from,
    required Object super.argument,
  }) : super(
         retry: null,
         name: r'hostPileFailureControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostPileFailureControllerHash();

  @override
  String toString() {
    return r'hostPileFailureControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  HostPileFailureController create() => HostPileFailureController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostPileFailure? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostPileFailure?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostPileFailureControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostPileFailureControllerHash() =>
    r'1ce7cb2b7b542d39bb11fca23eedb2cfff64abbb';

/// The last move on [list] that failed, such as one form's or one event's. It
/// stays over the person it is about until the next move.

final class HostPileFailureControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostPileFailureController,
          HostPileFailure?,
          HostPileFailure?,
          HostPileFailure?,
          Object
        > {
  HostPileFailureControllerFamily._()
    : super(
        retry: null,
        name: r'hostPileFailureControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The last move on [list] that failed, such as one form's or one event's. It
  /// stays over the person it is about until the next move.

  HostPileFailureControllerProvider call(Object list) =>
      HostPileFailureControllerProvider._(argument: list, from: this);

  @override
  String toString() => r'hostPileFailureControllerProvider';
}

/// The last move on [list] that failed, such as one form's or one event's. It
/// stays over the person it is about until the next move.

abstract class _$HostPileFailureController extends $Notifier<HostPileFailure?> {
  late final _$args = ref.$arg as Object;
  Object get list => _$args;

  HostPileFailure? build(Object list);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<HostPileFailure?, HostPileFailure?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<HostPileFailure?, HostPileFailure?>,
              HostPileFailure?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
