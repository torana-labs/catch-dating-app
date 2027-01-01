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

/// Whether the signed-in person can do [permission] for the organizer, for a
/// screen that knows only its id. The records they read already leave out
/// what they may not see; this hides what would be refused. True until the
/// organizer is known, when there is nothing to act on.

@ProviderFor(hostCan)
final hostCanProvider = HostCanFamily._();

/// Whether the signed-in person can do [permission] for the organizer, for a
/// screen that knows only its id. The records they read already leave out
/// what they may not see; this hides what would be refused. True until the
/// organizer is known, when there is nothing to act on.

final class HostCanProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the signed-in person can do [permission] for the organizer, for a
  /// screen that knows only its id. The records they read already leave out
  /// what they may not see; this hides what would be refused. True until the
  /// organizer is known, when there is nothing to act on.
  HostCanProvider._({
    required HostCanFamily super.from,
    required (String, OrganizerPermission) super.argument,
  }) : super(
         retry: null,
         name: r'hostCanProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostCanHash();

  @override
  String toString() {
    return r'hostCanProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    final argument = this.argument as (String, OrganizerPermission);
    return hostCan(ref, argument.$1, argument.$2);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostCanProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostCanHash() => r'345db6e9d875ea3c80d910c10b5c7f102d1ec32b';

/// Whether the signed-in person can do [permission] for the organizer, for a
/// screen that knows only its id. The records they read already leave out
/// what they may not see; this hides what would be refused. True until the
/// organizer is known, when there is nothing to act on.

final class HostCanFamily extends $Family
    with $FunctionalFamilyOverride<bool, (String, OrganizerPermission)> {
  HostCanFamily._()
    : super(
        retry: null,
        name: r'hostCanProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether the signed-in person can do [permission] for the organizer, for a
  /// screen that knows only its id. The records they read already leave out
  /// what they may not see; this hides what would be refused. True until the
  /// organizer is known, when there is nothing to act on.

  HostCanProvider call(String organizerId, OrganizerPermission permission) =>
      HostCanProvider._(argument: (organizerId, permission), from: this);

  @override
  String toString() => r'hostCanProvider';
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
    r'da6d5f4cb8150abb5d68d0cb4cb3f87ed25168f4';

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

/// The provider the organizer sells tickets through and where its account
/// stands, for someone who sees money. Null where the app connects none, and
/// the connection is null while it is read.

@ProviderFor(organizerPayments)
final organizerPaymentsProvider = OrganizerPaymentsFamily._();

/// The provider the organizer sells tickets through and where its account
/// stands, for someone who sees money. Null where the app connects none, and
/// the connection is null while it is read.

final class OrganizerPaymentsProvider
    extends
        $FunctionalProvider<
          ({OrganizerConnection? connection, String provider})?,
          ({OrganizerConnection? connection, String provider})?,
          ({OrganizerConnection? connection, String provider})?
        >
    with $Provider<({OrganizerConnection? connection, String provider})?> {
  /// The provider the organizer sells tickets through and where its account
  /// stands, for someone who sees money. Null where the app connects none, and
  /// the connection is null while it is read.
  OrganizerPaymentsProvider._({
    required OrganizerPaymentsFamily super.from,
    required OrganizerTabRequest super.argument,
  }) : super(
         retry: null,
         name: r'organizerPaymentsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$organizerPaymentsHash();

  @override
  String toString() {
    return r'organizerPaymentsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<({OrganizerConnection? connection, String provider})?>
  $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  ({OrganizerConnection? connection, String provider})? create(Ref ref) {
    final argument = this.argument as OrganizerTabRequest;
    return organizerPayments(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(
    ({OrganizerConnection? connection, String provider})? value,
  ) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<
            ({OrganizerConnection? connection, String provider})?
          >(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is OrganizerPaymentsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$organizerPaymentsHash() => r'a34f5f8afb9724122ba2f833b3177922af132e31';

/// The provider the organizer sells tickets through and where its account
/// stands, for someone who sees money. Null where the app connects none, and
/// the connection is null while it is read.

final class OrganizerPaymentsFamily extends $Family
    with
        $FunctionalFamilyOverride<
          ({OrganizerConnection? connection, String provider})?,
          OrganizerTabRequest
        > {
  OrganizerPaymentsFamily._()
    : super(
        retry: null,
        name: r'organizerPaymentsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The provider the organizer sells tickets through and where its account
  /// stands, for someone who sees money. Null where the app connects none, and
  /// the connection is null while it is read.

  OrganizerPaymentsProvider call(OrganizerTabRequest request) =>
      OrganizerPaymentsProvider._(argument: request, from: this);

  @override
  String toString() => r'organizerPaymentsProvider';
}
