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

/// While watched, reads the guest page again each time the organizer's saved
/// details change, since what was saved is on that page now.

@ProviderFor(organizerPagePreviewRefresh)
final organizerPagePreviewRefreshProvider =
    OrganizerPagePreviewRefreshFamily._();

/// While watched, reads the guest page again each time the organizer's saved
/// details change, since what was saved is on that page now.

final class OrganizerPagePreviewRefreshProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// While watched, reads the guest page again each time the organizer's saved
  /// details change, since what was saved is on that page now.
  OrganizerPagePreviewRefreshProvider._({
    required OrganizerPagePreviewRefreshFamily super.from,
    required String? super.argument,
  }) : super(
         retry: null,
         name: r'organizerPagePreviewRefreshProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$organizerPagePreviewRefreshHash();

  @override
  String toString() {
    return r'organizerPagePreviewRefreshProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    final argument = this.argument as String?;
    return organizerPagePreviewRefresh(ref, organizerId: argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is OrganizerPagePreviewRefreshProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$organizerPagePreviewRefreshHash() =>
    r'37022e00c17971eea4902efce558a775db67a338';

/// While watched, reads the guest page again each time the organizer's saved
/// details change, since what was saved is on that page now.

final class OrganizerPagePreviewRefreshFamily extends $Family
    with $FunctionalFamilyOverride<void, String?> {
  OrganizerPagePreviewRefreshFamily._()
    : super(
        retry: null,
        name: r'organizerPagePreviewRefreshProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// While watched, reads the guest page again each time the organizer's saved
  /// details change, since what was saved is on that page now.

  OrganizerPagePreviewRefreshProvider call({String? organizerId}) =>
      OrganizerPagePreviewRefreshProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'organizerPagePreviewRefreshProvider';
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

/// What [OrganizerTabRequest.uid] can do for the organizer, so its screens
/// show only what works. The server decides every request by the same
/// permissions. When they can't be read, a host keeps what hosts had before
/// permissions, which is less than any money or contact details.

@ProviderFor(organizerMember)
final organizerMemberProvider = OrganizerMemberFamily._();

/// What [OrganizerTabRequest.uid] can do for the organizer, so its screens
/// show only what works. The server decides every request by the same
/// permissions. When they can't be read, a host keeps what hosts had before
/// permissions, which is less than any money or contact details.

final class OrganizerMemberProvider
    extends
        $FunctionalProvider<OrganizerMember, OrganizerMember, OrganizerMember>
    with $Provider<OrganizerMember> {
  /// What [OrganizerTabRequest.uid] can do for the organizer, so its screens
  /// show only what works. The server decides every request by the same
  /// permissions. When they can't be read, a host keeps what hosts had before
  /// permissions, which is less than any money or contact details.
  OrganizerMemberProvider._({
    required OrganizerMemberFamily super.from,
    required OrganizerTabRequest super.argument,
  }) : super(
         retry: null,
         name: r'organizerMemberProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$organizerMemberHash();

  @override
  String toString() {
    return r'organizerMemberProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<OrganizerMember> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  OrganizerMember create(Ref ref) {
    final argument = this.argument as OrganizerTabRequest;
    return organizerMember(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrganizerMember value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrganizerMember>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is OrganizerMemberProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$organizerMemberHash() => r'69eb5d42dc2f268ecccb4e02d2a5779b7e5c5122';

/// What [OrganizerTabRequest.uid] can do for the organizer, so its screens
/// show only what works. The server decides every request by the same
/// permissions. When they can't be read, a host keeps what hosts had before
/// permissions, which is less than any money or contact details.

final class OrganizerMemberFamily extends $Family
    with $FunctionalFamilyOverride<OrganizerMember, OrganizerTabRequest> {
  OrganizerMemberFamily._()
    : super(
        retry: null,
        name: r'organizerMemberProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What [OrganizerTabRequest.uid] can do for the organizer, so its screens
  /// show only what works. The server decides every request by the same
  /// permissions. When they can't be read, a host keeps what hosts had before
  /// permissions, which is less than any money or contact details.

  OrganizerMemberProvider call(OrganizerTabRequest request) =>
      OrganizerMemberProvider._(argument: request, from: this);

  @override
  String toString() => r'organizerMemberProvider';
}

/// The Organizer tab composed from its read owners. Each row reads only what
/// the signed-in person may see, and a row whose figure is missing still
/// opens its screen.

@ProviderFor(organizerTabController)
final organizerTabControllerProvider = OrganizerTabControllerFamily._();

/// The Organizer tab composed from its read owners. Each row reads only what
/// the signed-in person may see, and a row whose figure is missing still
/// opens its screen.

final class OrganizerTabControllerProvider
    extends $FunctionalProvider<OrganizerState, OrganizerState, OrganizerState>
    with $Provider<OrganizerState> {
  /// The Organizer tab composed from its read owners. Each row reads only what
  /// the signed-in person may see, and a row whose figure is missing still
  /// opens its screen.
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
    r'59a4163dcf9b47d5eb412ae6005ec2f695545c99';

/// The Organizer tab composed from its read owners. Each row reads only what
/// the signed-in person may see, and a row whose figure is missing still
/// opens its screen.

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

  /// The Organizer tab composed from its read owners. Each row reads only what
  /// the signed-in person may see, and a row whose figure is missing still
  /// opens its screen.

  OrganizerTabControllerProvider call(OrganizerTabRequest request) =>
      OrganizerTabControllerProvider._(argument: request, from: this);

  @override
  String toString() => r'organizerTabControllerProvider';
}
