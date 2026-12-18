// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_rooms_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Rooms at [hotelId] (or the program's first hotel): the program and
/// the hotel's room board (a listener on its view).

@ProviderFor(hostProgramRoomsController)
final hostProgramRoomsControllerProvider = HostProgramRoomsControllerFamily._();

/// Rooms at [hotelId] (or the program's first hotel): the program and
/// the hotel's room board (a listener on its view).

final class HostProgramRoomsControllerProvider
    extends
        $FunctionalProvider<
          HostProgramRoomsState,
          HostProgramRoomsState,
          HostProgramRoomsState
        >
    with $Provider<HostProgramRoomsState> {
  /// Rooms at [hotelId] (or the program's first hotel): the program and
  /// the hotel's room board (a listener on its view).
  HostProgramRoomsControllerProvider._({
    required HostProgramRoomsControllerFamily super.from,
    required (String, String?) super.argument,
  }) : super(
         retry: null,
         name: r'hostProgramRoomsControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostProgramRoomsControllerHash();

  @override
  String toString() {
    return r'hostProgramRoomsControllerProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<HostProgramRoomsState> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostProgramRoomsState create(Ref ref) {
    final argument = this.argument as (String, String?);
    return hostProgramRoomsController(ref, argument.$1, argument.$2);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostProgramRoomsState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostProgramRoomsState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostProgramRoomsControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostProgramRoomsControllerHash() =>
    r'b314f50d1fab9120fedf44388c0d1d3af7c7d336';

/// Rooms at [hotelId] (or the program's first hotel): the program and
/// the hotel's room board (a listener on its view).

final class HostProgramRoomsControllerFamily extends $Family
    with $FunctionalFamilyOverride<HostProgramRoomsState, (String, String?)> {
  HostProgramRoomsControllerFamily._()
    : super(
        retry: null,
        name: r'hostProgramRoomsControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Rooms at [hotelId] (or the program's first hotel): the program and
  /// the hotel's room board (a listener on its view).

  HostProgramRoomsControllerProvider call(String programId, String? hotelId) =>
      HostProgramRoomsControllerProvider._(
        argument: (programId, hotelId),
        from: this,
      );

  @override
  String toString() => r'hostProgramRoomsControllerProvider';
}
