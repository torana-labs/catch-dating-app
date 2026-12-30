// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'matches_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The matches or stage turns of one event, composed from listeners only.

@ProviderFor(hostMatchesController)
final hostMatchesControllerProvider = HostMatchesControllerFamily._();

/// The matches or stage turns of one event, composed from listeners only.

final class HostMatchesControllerProvider
    extends
        $FunctionalProvider<
          HostMatchesState,
          HostMatchesState,
          HostMatchesState
        >
    with $Provider<HostMatchesState> {
  /// The matches or stage turns of one event, composed from listeners only.
  HostMatchesControllerProvider._({
    required HostMatchesControllerFamily super.from,
    required Event super.argument,
  }) : super(
         retry: null,
         name: r'hostMatchesControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostMatchesControllerHash();

  @override
  String toString() {
    return r'hostMatchesControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostMatchesState> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  HostMatchesState create(Ref ref) {
    final argument = this.argument as Event;
    return hostMatchesController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostMatchesState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostMatchesState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostMatchesControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostMatchesControllerHash() =>
    r'ba388fdf9b431a1e1003bb7a26050a5b757f1e67';

/// The matches or stage turns of one event, composed from listeners only.

final class HostMatchesControllerFamily extends $Family
    with $FunctionalFamilyOverride<HostMatchesState, Event> {
  HostMatchesControllerFamily._()
    : super(
        retry: null,
        name: r'hostMatchesControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The matches or stage turns of one event, composed from listeners only.

  HostMatchesControllerProvider call(Event event) =>
      HostMatchesControllerProvider._(argument: event, from: this);

  @override
  String toString() => r'hostMatchesControllerProvider';
}

/// What the host does to the matches. The board's listener brings back the
/// result of each, so nothing here invalidates a read.

@ProviderFor(HostMatchesCommands)
final hostMatchesCommandsProvider = HostMatchesCommandsProvider._();

/// What the host does to the matches. The board's listener brings back the
/// result of each, so nothing here invalidates a read.
final class HostMatchesCommandsProvider
    extends $NotifierProvider<HostMatchesCommands, void> {
  /// What the host does to the matches. The board's listener brings back the
  /// result of each, so nothing here invalidates a read.
  HostMatchesCommandsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostMatchesCommandsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostMatchesCommandsHash();

  @$internal
  @override
  HostMatchesCommands create() => HostMatchesCommands();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$hostMatchesCommandsHash() =>
    r'a8f286ae5a25b46cc6de1683a5e35ead848f2a83';

/// What the host does to the matches. The board's listener brings back the
/// result of each, so nothing here invalidates a read.

abstract class _$HostMatchesCommands extends $Notifier<void> {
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
