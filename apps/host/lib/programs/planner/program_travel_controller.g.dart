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
    r'5df76a9e3b72183192e1f38bdffff166f860b108';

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
