// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'organizer_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The organizer screens' common read: the signed-in account and its
/// operable organizers, a listener each. With [organizerId] the screen is
/// for that organizer; without it, for the one the shell has selected.

@ProviderFor(hostOrganizerScope)
final hostOrganizerScopeProvider = HostOrganizerScopeFamily._();

/// The organizer screens' common read: the signed-in account and its
/// operable organizers, a listener each. With [organizerId] the screen is
/// for that organizer; without it, for the one the shell has selected.

final class HostOrganizerScopeProvider
    extends
        $FunctionalProvider<
          HostOrganizerScopeRead,
          HostOrganizerScopeRead,
          HostOrganizerScopeRead
        >
    with $Provider<HostOrganizerScopeRead> {
  /// The organizer screens' common read: the signed-in account and its
  /// operable organizers, a listener each. With [organizerId] the screen is
  /// for that organizer; without it, for the one the shell has selected.
  HostOrganizerScopeProvider._({
    required HostOrganizerScopeFamily super.from,
    required String? super.argument,
  }) : super(
         retry: null,
         name: r'hostOrganizerScopeProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostOrganizerScopeHash();

  @override
  String toString() {
    return r'hostOrganizerScopeProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostOrganizerScopeRead> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostOrganizerScopeRead create(Ref ref) {
    final argument = this.argument as String?;
    return hostOrganizerScope(ref, organizerId: argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostOrganizerScopeRead value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostOrganizerScopeRead>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostOrganizerScopeProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostOrganizerScopeHash() =>
    r'622402daa0d114bccadae02b4102126e5fd75392';

/// The organizer screens' common read: the signed-in account and its
/// operable organizers, a listener each. With [organizerId] the screen is
/// for that organizer; without it, for the one the shell has selected.

final class HostOrganizerScopeFamily extends $Family
    with $FunctionalFamilyOverride<HostOrganizerScopeRead, String?> {
  HostOrganizerScopeFamily._()
    : super(
        retry: null,
        name: r'hostOrganizerScopeProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The organizer screens' common read: the signed-in account and its
  /// operable organizers, a listener each. With [organizerId] the screen is
  /// for that organizer; without it, for the one the shell has selected.

  HostOrganizerScopeProvider call({String? organizerId}) =>
      HostOrganizerScopeProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'hostOrganizerScopeProvider';
}

/// The organizer screens' commands on their reads.

@ProviderFor(hostOrganizerReadActions)
final hostOrganizerReadActionsProvider = HostOrganizerReadActionsProvider._();

/// The organizer screens' commands on their reads.

final class HostOrganizerReadActionsProvider
    extends
        $FunctionalProvider<
          HostOrganizerReadActions,
          HostOrganizerReadActions,
          HostOrganizerReadActions
        >
    with $Provider<HostOrganizerReadActions> {
  /// The organizer screens' commands on their reads.
  HostOrganizerReadActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostOrganizerReadActionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostOrganizerReadActionsHash();

  @$internal
  @override
  $ProviderElement<HostOrganizerReadActions> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostOrganizerReadActions create(Ref ref) {
    return hostOrganizerReadActions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostOrganizerReadActions value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostOrganizerReadActions>(value),
    );
  }
}

String _$hostOrganizerReadActionsHash() =>
    r'b9b1c5a7c614e1d0a567db421fc5ae43cb90cdb9';

/// The Organiser tab composed from its read owners: the organizer listener
/// the screen already holds, the cached thirty-day host report Today also
/// reads, the newest Catch bill for owners and the signed-in profile.

@ProviderFor(organizerTabController)
final organizerTabControllerProvider = OrganizerTabControllerFamily._();

/// The Organiser tab composed from its read owners: the organizer listener
/// the screen already holds, the cached thirty-day host report Today also
/// reads, the newest Catch bill for owners and the signed-in profile.

final class OrganizerTabControllerProvider
    extends $FunctionalProvider<OrganizerState, OrganizerState, OrganizerState>
    with $Provider<OrganizerState> {
  /// The Organiser tab composed from its read owners: the organizer listener
  /// the screen already holds, the cached thirty-day host report Today also
  /// reads, the newest Catch bill for owners and the signed-in profile.
  OrganizerTabControllerProvider._({
    required OrganizerTabControllerFamily super.from,
    required OrganizerTabRequest super.argument,
  }) : super(
         retry: null,
         name: r'organizerTabControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$organizerTabControllerHash();

  @override
  String toString() {
    return r'organizerTabControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<OrganizerState> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  OrganizerState create(Ref ref) {
    final argument = this.argument as OrganizerTabRequest;
    return organizerTabController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrganizerState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrganizerState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is OrganizerTabControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$organizerTabControllerHash() =>
    r'9bf1ecc337fab0b906c6a71ed6611d2d669cb615';

/// The Organiser tab composed from its read owners: the organizer listener
/// the screen already holds, the cached thirty-day host report Today also
/// reads, the newest Catch bill for owners and the signed-in profile.

final class OrganizerTabControllerFamily extends $Family
    with $FunctionalFamilyOverride<OrganizerState, OrganizerTabRequest> {
  OrganizerTabControllerFamily._()
    : super(
        retry: null,
        name: r'organizerTabControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The Organiser tab composed from its read owners: the organizer listener
  /// the screen already holds, the cached thirty-day host report Today also
  /// reads, the newest Catch bill for owners and the signed-in profile.

  OrganizerTabControllerProvider call(OrganizerTabRequest request) =>
      OrganizerTabControllerProvider._(argument: request, from: this);

  @override
  String toString() => r'organizerTabControllerProvider';
}
