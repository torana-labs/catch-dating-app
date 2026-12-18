// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The program the planner screens read: `getOrganizerProgram` for the
/// settings, schedule, pickup points and hotels, and `listProgramGuests`
/// for the guests, households, groups and answers. Both are callables; the
/// schedule shows while the guest list is still loading.

@ProviderFor(hostProgramController)
final hostProgramControllerProvider = HostProgramControllerFamily._();

/// The program the planner screens read: `getOrganizerProgram` for the
/// settings, schedule, pickup points and hotels, and `listProgramGuests`
/// for the guests, households, groups and answers. Both are callables; the
/// schedule shows while the guest list is still loading.

final class HostProgramControllerProvider
    extends
        $FunctionalProvider<
          HostProgramState,
          HostProgramState,
          HostProgramState
        >
    with $Provider<HostProgramState> {
  /// The program the planner screens read: `getOrganizerProgram` for the
  /// settings, schedule, pickup points and hotels, and `listProgramGuests`
  /// for the guests, households, groups and answers. Both are callables; the
  /// schedule shows while the guest list is still loading.
  HostProgramControllerProvider._({
    required HostProgramControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostProgramControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostProgramControllerHash();

  @override
  String toString() {
    return r'hostProgramControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostProgramState> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  HostProgramState create(Ref ref) {
    final argument = this.argument as String;
    return hostProgramController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostProgramState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostProgramState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostProgramControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostProgramControllerHash() =>
    r'639b8007b70d30a875d9bede2151800dd569e04f';

/// The program the planner screens read: `getOrganizerProgram` for the
/// settings, schedule, pickup points and hotels, and `listProgramGuests`
/// for the guests, households, groups and answers. Both are callables; the
/// schedule shows while the guest list is still loading.

final class HostProgramControllerFamily extends $Family
    with $FunctionalFamilyOverride<HostProgramState, String> {
  HostProgramControllerFamily._()
    : super(
        retry: null,
        name: r'hostProgramControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The program the planner screens read: `getOrganizerProgram` for the
  /// settings, schedule, pickup points and hotels, and `listProgramGuests`
  /// for the guests, households, groups and answers. Both are callables; the
  /// schedule shows while the guest list is still loading.

  HostProgramControllerProvider call(String programId) =>
      HostProgramControllerProvider._(argument: programId, from: this);

  @override
  String toString() => r'hostProgramControllerProvider';
}

/// The command that reads program views again.

@ProviderFor(hostProgramReadActions)
final hostProgramReadActionsProvider = HostProgramReadActionsProvider._();

/// The command that reads program views again.

final class HostProgramReadActionsProvider
    extends
        $FunctionalProvider<
          HostProgramReadActions,
          HostProgramReadActions,
          HostProgramReadActions
        >
    with $Provider<HostProgramReadActions> {
  /// The command that reads program views again.
  HostProgramReadActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostProgramReadActionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostProgramReadActionsHash();

  @$internal
  @override
  $ProviderElement<HostProgramReadActions> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostProgramReadActions create(Ref ref) {
    return hostProgramReadActions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostProgramReadActions value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostProgramReadActions>(value),
    );
  }
}

String _$hostProgramReadActionsHash() =>
    r'2cbee1e3e2ef9c442ca6ed94db1101b2e0d20b13';
