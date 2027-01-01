// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'person_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// One person from five listeners: the directory row (name, tags,
/// revision), the contact detail read model (attendance, revenue, nights),
/// the team's notes, the calls it logged and the organizer, whose
/// market currency spend is shown in. A write reaches the page through them.
/// An organizer read that fails does not fail the page: spend falls back to
/// the catalog default currency. Nor do the calls, which arrive after the
/// page and say so when they cannot be read. Where they came from, their
/// WhatsApp answers and their messages have no listener: the server reads
/// them once each time the page opens, and they arrive after it too.

@ProviderFor(hostPersonController)
final hostPersonControllerProvider = HostPersonControllerFamily._();

/// One person from five listeners: the directory row (name, tags,
/// revision), the contact detail read model (attendance, revenue, nights),
/// the team's notes, the calls it logged and the organizer, whose
/// market currency spend is shown in. A write reaches the page through them.
/// An organizer read that fails does not fail the page: spend falls back to
/// the catalog default currency. Nor do the calls, which arrive after the
/// page and say so when they cannot be read. Where they came from, their
/// WhatsApp answers and their messages have no listener: the server reads
/// them once each time the page opens, and they arrive after it too.

final class HostPersonControllerProvider
    extends
        $FunctionalProvider<HostPersonState, HostPersonState, HostPersonState>
    with $Provider<HostPersonState> {
  /// One person from five listeners: the directory row (name, tags,
  /// revision), the contact detail read model (attendance, revenue, nights),
  /// the team's notes, the calls it logged and the organizer, whose
  /// market currency spend is shown in. A write reaches the page through them.
  /// An organizer read that fails does not fail the page: spend falls back to
  /// the catalog default currency. Nor do the calls, which arrive after the
  /// page and say so when they cannot be read. Where they came from, their
  /// WhatsApp answers and their messages have no listener: the server reads
  /// them once each time the page opens, and they arrive after it too.
  HostPersonControllerProvider._({
    required HostPersonControllerFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'hostPersonControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostPersonControllerHash();

  @override
  String toString() {
    return r'hostPersonControllerProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<HostPersonState> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  HostPersonState create(Ref ref) {
    final argument = this.argument as (String, String);
    return hostPersonController(ref, argument.$1, argument.$2);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostPersonState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostPersonState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostPersonControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostPersonControllerHash() =>
    r'dd5369e3139878bd778c28303628ef8a17f6b306';

/// One person from five listeners: the directory row (name, tags,
/// revision), the contact detail read model (attendance, revenue, nights),
/// the team's notes, the calls it logged and the organizer, whose
/// market currency spend is shown in. A write reaches the page through them.
/// An organizer read that fails does not fail the page: spend falls back to
/// the catalog default currency. Nor do the calls, which arrive after the
/// page and say so when they cannot be read. Where they came from, their
/// WhatsApp answers and their messages have no listener: the server reads
/// them once each time the page opens, and they arrive after it too.

final class HostPersonControllerFamily extends $Family
    with $FunctionalFamilyOverride<HostPersonState, (String, String)> {
  HostPersonControllerFamily._()
    : super(
        retry: null,
        name: r'hostPersonControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One person from five listeners: the directory row (name, tags,
  /// revision), the contact detail read model (attendance, revenue, nights),
  /// the team's notes, the calls it logged and the organizer, whose
  /// market currency spend is shown in. A write reaches the page through them.
  /// An organizer read that fails does not fail the page: spend falls back to
  /// the catalog default currency. Nor do the calls, which arrive after the
  /// page and say so when they cannot be read. Where they came from, their
  /// WhatsApp answers and their messages have no listener: the server reads
  /// them once each time the page opens, and they arrive after it too.

  HostPersonControllerProvider call(String organizerId, String contactId) =>
      HostPersonControllerProvider._(
        argument: (organizerId, contactId),
        from: this,
      );

  @override
  String toString() => r'hostPersonControllerProvider';
}

/// What the host started on this person, from the commands' own mutations.

@ProviderFor(hostPersonAttempts)
final hostPersonAttemptsProvider = HostPersonAttemptsFamily._();

/// What the host started on this person, from the commands' own mutations.

final class HostPersonAttemptsProvider
    extends
        $FunctionalProvider<
          HostPersonAttempts,
          HostPersonAttempts,
          HostPersonAttempts
        >
    with $Provider<HostPersonAttempts> {
  /// What the host started on this person, from the commands' own mutations.
  HostPersonAttemptsProvider._({
    required HostPersonAttemptsFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'hostPersonAttemptsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostPersonAttemptsHash();

  @override
  String toString() {
    return r'hostPersonAttemptsProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<HostPersonAttempts> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostPersonAttempts create(Ref ref) {
    final argument = this.argument as (String, String);
    return hostPersonAttempts(ref, argument.$1, argument.$2);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostPersonAttempts value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostPersonAttempts>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostPersonAttemptsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostPersonAttemptsHash() =>
    r'49f8b2d252877053b16e6bbc069bd5617fadf76e';

/// What the host started on this person, from the commands' own mutations.

final class HostPersonAttemptsFamily extends $Family
    with $FunctionalFamilyOverride<HostPersonAttempts, (String, String)> {
  HostPersonAttemptsFamily._()
    : super(
        retry: null,
        name: r'hostPersonAttemptsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What the host started on this person, from the commands' own mutations.

  HostPersonAttemptsProvider call(String organizerId, String contactId) =>
      HostPersonAttemptsProvider._(
        argument: (organizerId, contactId),
        from: this,
      );

  @override
  String toString() => r'hostPersonAttemptsProvider';
}

/// The existing contact commands the People pages use: add a note, set the
/// tags, and open a conversation with the person.

@ProviderFor(hostPeopleCommands)
final hostPeopleCommandsProvider = HostPeopleCommandsProvider._();

/// The existing contact commands the People pages use: add a note, set the
/// tags, and open a conversation with the person.

final class HostPeopleCommandsProvider
    extends
        $FunctionalProvider<
          HostPeopleCommands,
          HostPeopleCommands,
          HostPeopleCommands
        >
    with $Provider<HostPeopleCommands> {
  /// The existing contact commands the People pages use: add a note, set the
  /// tags, and open a conversation with the person.
  HostPeopleCommandsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostPeopleCommandsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostPeopleCommandsHash();

  @$internal
  @override
  $ProviderElement<HostPeopleCommands> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostPeopleCommands create(Ref ref) {
    return hostPeopleCommands(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostPeopleCommands value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostPeopleCommands>(value),
    );
  }
}

String _$hostPeopleCommandsHash() =>
    r'742e4223e1bffe0d5e90539365cc6f130f3d449b';

/// The commands that start this screen's reads again.

@ProviderFor(hostPersonReadActions)
final hostPersonReadActionsProvider = HostPersonReadActionsProvider._();

/// The commands that start this screen's reads again.

final class HostPersonReadActionsProvider
    extends
        $FunctionalProvider<
          HostPersonReadActions,
          HostPersonReadActions,
          HostPersonReadActions
        >
    with $Provider<HostPersonReadActions> {
  /// The commands that start this screen's reads again.
  HostPersonReadActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostPersonReadActionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostPersonReadActionsHash();

  @$internal
  @override
  $ProviderElement<HostPersonReadActions> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostPersonReadActions create(Ref ref) {
    return hostPersonReadActions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostPersonReadActions value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostPersonReadActions>(value),
    );
  }
}

String _$hostPersonReadActionsHash() =>
    r'0999278603ca6a91637616b8d886ef2390a3e57d';
