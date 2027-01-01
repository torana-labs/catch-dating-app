// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_travel_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Travel across every pickup point: the program, the arrivals roster, each
/// hotel's departures, the transport plan (a callable), the trips and the car
/// companies, all but the plan through listeners.

@ProviderFor(hostProgramTravelController)
final hostProgramTravelControllerProvider =
    HostProgramTravelControllerFamily._();

/// Travel across every pickup point: the program, the arrivals roster, each
/// hotel's departures, the transport plan (a callable), the trips and the car
/// companies, all but the plan through listeners.

final class HostProgramTravelControllerProvider
    extends
        $FunctionalProvider<
          HostProgramTravelState,
          HostProgramTravelState,
          HostProgramTravelState
        >
    with $Provider<HostProgramTravelState> {
  /// Travel across every pickup point: the program, the arrivals roster, each
  /// hotel's departures, the transport plan (a callable), the trips and the car
  /// companies, all but the plan through listeners.
  HostProgramTravelControllerProvider._({
    required HostProgramTravelControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostProgramTravelControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostProgramTravelControllerHash();

  @override
  String toString() {
    return r'hostProgramTravelControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostProgramTravelState> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostProgramTravelState create(Ref ref) {
    final argument = this.argument as String;
    return hostProgramTravelController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostProgramTravelState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostProgramTravelState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostProgramTravelControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostProgramTravelControllerHash() =>
    r'a1691211b52afff2bbd1beeef12a516a4c206075';

/// Travel across every pickup point: the program, the arrivals roster, each
/// hotel's departures, the transport plan (a callable), the trips and the car
/// companies, all but the plan through listeners.

final class HostProgramTravelControllerFamily extends $Family
    with $FunctionalFamilyOverride<HostProgramTravelState, String> {
  HostProgramTravelControllerFamily._()
    : super(
        retry: null,
        name: r'hostProgramTravelControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Travel across every pickup point: the program, the arrivals roster, each
  /// hotel's departures, the transport plan (a callable), the trips and the car
  /// companies, all but the plan through listeners.

  HostProgramTravelControllerProvider call(String programId) =>
      HostProgramTravelControllerProvider._(argument: programId, from: this);

  @override
  String toString() => r'hostProgramTravelControllerProvider';
}

/// What the last change on Travel could not save, until the next try.

@ProviderFor(HostProgramTravelFailures)
final hostProgramTravelFailuresProvider = HostProgramTravelFailuresFamily._();

/// What the last change on Travel could not save, until the next try.
final class HostProgramTravelFailuresProvider
    extends
        $NotifierProvider<
          HostProgramTravelFailures,
          HostProgramTravelFailure?
        > {
  /// What the last change on Travel could not save, until the next try.
  HostProgramTravelFailuresProvider._({
    required HostProgramTravelFailuresFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostProgramTravelFailuresProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostProgramTravelFailuresHash();

  @override
  String toString() {
    return r'hostProgramTravelFailuresProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  HostProgramTravelFailures create() => HostProgramTravelFailures();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostProgramTravelFailure? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostProgramTravelFailure?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostProgramTravelFailuresProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostProgramTravelFailuresHash() =>
    r'283bb787af05736d5e3f26abd1f4893c86f463d9';

/// What the last change on Travel could not save, until the next try.

final class HostProgramTravelFailuresFamily extends $Family
    with
        $ClassFamilyOverride<
          HostProgramTravelFailures,
          HostProgramTravelFailure?,
          HostProgramTravelFailure?,
          HostProgramTravelFailure?,
          String
        > {
  HostProgramTravelFailuresFamily._()
    : super(
        retry: null,
        name: r'hostProgramTravelFailuresProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What the last change on Travel could not save, until the next try.

  HostProgramTravelFailuresProvider call(String programId) =>
      HostProgramTravelFailuresProvider._(argument: programId, from: this);

  @override
  String toString() => r'hostProgramTravelFailuresProvider';
}

/// What the last change on Travel could not save, until the next try.

abstract class _$HostProgramTravelFailures
    extends $Notifier<HostProgramTravelFailure?> {
  late final _$args = ref.$arg as String;
  String get programId => _$args;

  HostProgramTravelFailure? build(String programId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<HostProgramTravelFailure?, HostProgramTravelFailure?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<HostProgramTravelFailure?, HostProgramTravelFailure?>,
              HostProgramTravelFailure?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
