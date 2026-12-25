// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'messages_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Messages, composed from the Catch conversations listener and its older
/// pages, the WhatsApp threads listener and its pages, the group threads
/// of the send history, the organizer's
/// events (for Tonight and the filter's Event group), their programs and the
/// chosen event's bookings (for Booked and Prospective). A program scope reads only that program's verified
/// identity: no source carries per-message program provenance.

@ProviderFor(hostMessagesController)
final hostMessagesControllerProvider = HostMessagesControllerFamily._();

/// Messages, composed from the Catch conversations listener and its older
/// pages, the WhatsApp threads listener and its pages, the group threads
/// of the send history, the organizer's
/// events (for Tonight and the filter's Event group), their programs and the
/// chosen event's bookings (for Booked and Prospective). A program scope reads only that program's verified
/// identity: no source carries per-message program provenance.

final class HostMessagesControllerProvider
    extends
        $FunctionalProvider<
          HostMessagesState,
          HostMessagesState,
          HostMessagesState
        >
    with $Provider<HostMessagesState> {
  /// Messages, composed from the Catch conversations listener and its older
  /// pages, the WhatsApp threads listener and its pages, the group threads
  /// of the send history, the organizer's
  /// events (for Tonight and the filter's Event group), their programs and the
  /// chosen event's bookings (for Booked and Prospective). A program scope reads only that program's verified
  /// identity: no source carries per-message program provenance.
  HostMessagesControllerProvider._({
    required HostMessagesControllerFamily super.from,
    required HostMessagesRequest super.argument,
  }) : super(
         retry: null,
         name: r'hostMessagesControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostMessagesControllerHash();

  @override
  String toString() {
    return r'hostMessagesControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostMessagesState> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostMessagesState create(Ref ref) {
    final argument = this.argument as HostMessagesRequest;
    return hostMessagesController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostMessagesState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostMessagesState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostMessagesControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostMessagesControllerHash() =>
    r'b0e3785a1c40fb14bf1504f3868b988ea36a1122';

/// Messages, composed from the Catch conversations listener and its older
/// pages, the WhatsApp threads listener and its pages, the group threads
/// of the send history, the organizer's
/// events (for Tonight and the filter's Event group), their programs and the
/// chosen event's bookings (for Booked and Prospective). A program scope reads only that program's verified
/// identity: no source carries per-message program provenance.

final class HostMessagesControllerFamily extends $Family
    with $FunctionalFamilyOverride<HostMessagesState, HostMessagesRequest> {
  HostMessagesControllerFamily._()
    : super(
        retry: null,
        name: r'hostMessagesControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Messages, composed from the Catch conversations listener and its older
  /// pages, the WhatsApp threads listener and its pages, the group threads
  /// of the send history, the organizer's
  /// events (for Tonight and the filter's Event group), their programs and the
  /// chosen event's bookings (for Booked and Prospective). A program scope reads only that program's verified
  /// identity: no source carries per-message program provenance.

  HostMessagesControllerProvider call(HostMessagesRequest request) =>
      HostMessagesControllerProvider._(argument: request, from: this);

  @override
  String toString() => r'hostMessagesControllerProvider';
}

/// The commands that start this screen's reads again.

@ProviderFor(hostMessagesReadActions)
final hostMessagesReadActionsProvider = HostMessagesReadActionsProvider._();

/// The commands that start this screen's reads again.

final class HostMessagesReadActionsProvider
    extends
        $FunctionalProvider<
          HostMessagesReadActions,
          HostMessagesReadActions,
          HostMessagesReadActions
        >
    with $Provider<HostMessagesReadActions> {
  /// The commands that start this screen's reads again.
  HostMessagesReadActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostMessagesReadActionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostMessagesReadActionsHash();

  @$internal
  @override
  $ProviderElement<HostMessagesReadActions> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostMessagesReadActions create(Ref ref) {
    return hostMessagesReadActions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostMessagesReadActions value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostMessagesReadActions>(value),
    );
  }
}

String _$hostMessagesReadActionsHash() =>
    r'4a36fa6b3961a21e9c1178eada3627d81c19b195';
