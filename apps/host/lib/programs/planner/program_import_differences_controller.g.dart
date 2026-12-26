// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_import_differences_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The guests waiting for an answer about their details, for someone who may
/// give one: settling takes the same duty as detaching a journey. Nothing
/// while they load, or when they cannot be read; adding a list goes on.

@ProviderFor(hostProgramImportDifferences)
final hostProgramImportDifferencesProvider =
    HostProgramImportDifferencesFamily._();

/// The guests waiting for an answer about their details, for someone who may
/// give one: settling takes the same duty as detaching a journey. Nothing
/// while they load, or when they cannot be read; adding a list goes on.

final class HostProgramImportDifferencesProvider
    extends
        $FunctionalProvider<
          ProgramGuestDifferences?,
          ProgramGuestDifferences?,
          ProgramGuestDifferences?
        >
    with $Provider<ProgramGuestDifferences?> {
  /// The guests waiting for an answer about their details, for someone who may
  /// give one: settling takes the same duty as detaching a journey. Nothing
  /// while they load, or when they cannot be read; adding a list goes on.
  HostProgramImportDifferencesProvider._({
    required HostProgramImportDifferencesFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostProgramImportDifferencesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostProgramImportDifferencesHash();

  @override
  String toString() {
    return r'hostProgramImportDifferencesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<ProgramGuestDifferences?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ProgramGuestDifferences? create(Ref ref) {
    final argument = this.argument as String;
    return hostProgramImportDifferences(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ProgramGuestDifferences? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ProgramGuestDifferences?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostProgramImportDifferencesProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostProgramImportDifferencesHash() =>
    r'e411d0c0286e5279ba37b1653445f7a2da00c395';

/// The guests waiting for an answer about their details, for someone who may
/// give one: settling takes the same duty as detaching a journey. Nothing
/// while they load, or when they cannot be read; adding a list goes on.

final class HostProgramImportDifferencesFamily extends $Family
    with $FunctionalFamilyOverride<ProgramGuestDifferences?, String> {
  HostProgramImportDifferencesFamily._()
    : super(
        retry: null,
        name: r'hostProgramImportDifferencesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The guests waiting for an answer about their details, for someone who may
  /// give one: settling takes the same duty as detaching a journey. Nothing
  /// while they load, or when they cannot be read; adding a list goes on.

  HostProgramImportDifferencesProvider call(String programId) =>
      HostProgramImportDifferencesProvider._(argument: programId, from: this);

  @override
  String toString() => r'hostProgramImportDifferencesProvider';
}

/// Settles which of a guest's differing details are right, then reads who is
/// left. The guest list's own listener shows the change.

@ProviderFor(HostProgramImportDifferenceCommands)
final hostProgramImportDifferenceCommandsProvider =
    HostProgramImportDifferenceCommandsProvider._();

/// Settles which of a guest's differing details are right, then reads who is
/// left. The guest list's own listener shows the change.
final class HostProgramImportDifferenceCommandsProvider
    extends $NotifierProvider<HostProgramImportDifferenceCommands, void> {
  /// Settles which of a guest's differing details are right, then reads who is
  /// left. The guest list's own listener shows the change.
  HostProgramImportDifferenceCommandsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostProgramImportDifferenceCommandsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() =>
      _$hostProgramImportDifferenceCommandsHash();

  @$internal
  @override
  HostProgramImportDifferenceCommands create() =>
      HostProgramImportDifferenceCommands();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$hostProgramImportDifferenceCommandsHash() =>
    r'8a5b04091360f91a385586d6f42b347ed5539957';

/// Settles which of a guest's differing details are right, then reads who is
/// left. The guest list's own listener shows the change.

abstract class _$HostProgramImportDifferenceCommands extends $Notifier<void> {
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
