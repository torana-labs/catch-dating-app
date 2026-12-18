// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_import_detach_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the viewer may detach a journey from its travel party: the
/// coordinator duty or the program owner, as `detachProgramTravelLeg`
/// requires. The guest list check itself needs only guest relations, so a
/// planner can see a party-blocked row without being able to clear it.

@ProviderFor(hostProgramImportCanDetach)
final hostProgramImportCanDetachProvider = HostProgramImportCanDetachFamily._();

/// Whether the viewer may detach a journey from its travel party: the
/// coordinator duty or the program owner, as `detachProgramTravelLeg`
/// requires. The guest list check itself needs only guest relations, so a
/// planner can see a party-blocked row without being able to clear it.

final class HostProgramImportCanDetachProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Whether the viewer may detach a journey from its travel party: the
  /// coordinator duty or the program owner, as `detachProgramTravelLeg`
  /// requires. The guest list check itself needs only guest relations, so a
  /// planner can see a party-blocked row without being able to clear it.
  HostProgramImportCanDetachProvider._({
    required HostProgramImportCanDetachFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostProgramImportCanDetachProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostProgramImportCanDetachHash();

  @override
  String toString() {
    return r'hostProgramImportCanDetachProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    final argument = this.argument as String;
    return hostProgramImportCanDetach(ref, argument);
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
    return other is HostProgramImportCanDetachProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostProgramImportCanDetachHash() =>
    r'6d36644ed3b1050f1a9419ed117f0593a3c32545';

/// Whether the viewer may detach a journey from its travel party: the
/// coordinator duty or the program owner, as `detachProgramTravelLeg`
/// requires. The guest list check itself needs only guest relations, so a
/// planner can see a party-blocked row without being able to clear it.

final class HostProgramImportCanDetachFamily extends $Family
    with $FunctionalFamilyOverride<bool, String> {
  HostProgramImportCanDetachFamily._()
    : super(
        retry: null,
        name: r'hostProgramImportCanDetachProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether the viewer may detach a journey from its travel party: the
  /// coordinator duty or the program owner, as `detachProgramTravelLeg`
  /// requires. The guest list check itself needs only guest relations, so a
  /// planner can see a party-blocked row without being able to clear it.

  HostProgramImportCanDetachProvider call(String programId) =>
      HostProgramImportCanDetachProvider._(argument: programId, from: this);

  @override
  String toString() => r'hostProgramImportCanDetachProvider';
}

/// Detaching a journey the guest list check found blocked by its travel
/// party: one `detachProgramTravelLeg` command, fenced by the revision the
/// check returned. It invalidates no read: the arrivals and trips listeners
/// deliver the change, and the import screen checks the list again.

@ProviderFor(HostProgramImportDetachCommands)
final hostProgramImportDetachCommandsProvider =
    HostProgramImportDetachCommandsProvider._();

/// Detaching a journey the guest list check found blocked by its travel
/// party: one `detachProgramTravelLeg` command, fenced by the revision the
/// check returned. It invalidates no read: the arrivals and trips listeners
/// deliver the change, and the import screen checks the list again.
final class HostProgramImportDetachCommandsProvider
    extends $NotifierProvider<HostProgramImportDetachCommands, void> {
  /// Detaching a journey the guest list check found blocked by its travel
  /// party: one `detachProgramTravelLeg` command, fenced by the revision the
  /// check returned. It invalidates no read: the arrivals and trips listeners
  /// deliver the change, and the import screen checks the list again.
  HostProgramImportDetachCommandsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostProgramImportDetachCommandsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostProgramImportDetachCommandsHash();

  @$internal
  @override
  HostProgramImportDetachCommands create() => HostProgramImportDetachCommands();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$hostProgramImportDetachCommandsHash() =>
    r'a68547e1337b11f9a533a5967fef0affb704f284';

/// Detaching a journey the guest list check found blocked by its travel
/// party: one `detachProgramTravelLeg` command, fenced by the revision the
/// check returned. It invalidates no read: the arrivals and trips listeners
/// deliver the change, and the import screen checks the list again.

abstract class _$HostProgramImportDetachCommands extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
