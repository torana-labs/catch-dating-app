// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'live_room_map_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The seat map for [event]: null data when the night has no saved layout,
/// and the layout's and the seats' own loading or failure otherwise, so a
/// seat read that failed is not drawn as an empty room. It reads the plan,
/// the selected layout, the group and rotation assignments and the seated
/// guests' names through the listeners and profile read the old console
/// used.

@ProviderFor(hostLiveRoomMap)
final hostLiveRoomMapProvider = HostLiveRoomMapFamily._();

/// The seat map for [event]: null data when the night has no saved layout,
/// and the layout's and the seats' own loading or failure otherwise, so a
/// seat read that failed is not drawn as an empty room. It reads the plan,
/// the selected layout, the group and rotation assignments and the seated
/// guests' names through the listeners and profile read the old console
/// used.

final class HostLiveRoomMapProvider
    extends
        $FunctionalProvider<
          CatchAsyncState<HostLiveRoomMap?>,
          CatchAsyncState<HostLiveRoomMap?>,
          CatchAsyncState<HostLiveRoomMap?>
        >
    with $Provider<CatchAsyncState<HostLiveRoomMap?>> {
  /// The seat map for [event]: null data when the night has no saved layout,
  /// and the layout's and the seats' own loading or failure otherwise, so a
  /// seat read that failed is not drawn as an empty room. It reads the plan,
  /// the selected layout, the group and rotation assignments and the seated
  /// guests' names through the listeners and profile read the old console
  /// used.
  HostLiveRoomMapProvider._({
    required HostLiveRoomMapFamily super.from,
    required Event super.argument,
  }) : super(
         retry: null,
         name: r'hostLiveRoomMapProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostLiveRoomMapHash();

  @override
  String toString() {
    return r'hostLiveRoomMapProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<CatchAsyncState<HostLiveRoomMap?>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  CatchAsyncState<HostLiveRoomMap?> create(Ref ref) {
    final argument = this.argument as Event;
    return hostLiveRoomMap(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CatchAsyncState<HostLiveRoomMap?> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CatchAsyncState<HostLiveRoomMap?>>(
        value,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostLiveRoomMapProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostLiveRoomMapHash() => r'a0d4fff239381fd2aed7c9b5763c8097c5cdea59';

/// The seat map for [event]: null data when the night has no saved layout,
/// and the layout's and the seats' own loading or failure otherwise, so a
/// seat read that failed is not drawn as an empty room. It reads the plan,
/// the selected layout, the group and rotation assignments and the seated
/// guests' names through the listeners and profile read the old console
/// used.

final class HostLiveRoomMapFamily extends $Family
    with $FunctionalFamilyOverride<CatchAsyncState<HostLiveRoomMap?>, Event> {
  HostLiveRoomMapFamily._()
    : super(
        retry: null,
        name: r'hostLiveRoomMapProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The seat map for [event]: null data when the night has no saved layout,
  /// and the layout's and the seats' own loading or failure otherwise, so a
  /// seat read that failed is not drawn as an empty room. It reads the plan,
  /// the selected layout, the group and rotation assignments and the seated
  /// guests' names through the listeners and profile read the old console
  /// used.

  HostLiveRoomMapProvider call(Event event) =>
      HostLiveRoomMapProvider._(argument: event, from: this);

  @override
  String toString() => r'hostLiveRoomMapProvider';
}
