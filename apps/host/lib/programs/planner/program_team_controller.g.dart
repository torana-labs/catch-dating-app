// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_team_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The team: the program and the live `programStaffViews` rows.

@ProviderFor(hostProgramTeamController)
final hostProgramTeamControllerProvider = HostProgramTeamControllerFamily._();

/// The team: the program and the live `programStaffViews` rows.

final class HostProgramTeamControllerProvider
    extends
        $FunctionalProvider<
          HostProgramReport<ProgramStaffList>,
          HostProgramReport<ProgramStaffList>,
          HostProgramReport<ProgramStaffList>
        >
    with $Provider<HostProgramReport<ProgramStaffList>> {
  /// The team: the program and the live `programStaffViews` rows.
  HostProgramTeamControllerProvider._({
    required HostProgramTeamControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostProgramTeamControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostProgramTeamControllerHash();

  @override
  String toString() {
    return r'hostProgramTeamControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostProgramReport<ProgramStaffList>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostProgramReport<ProgramStaffList> create(Ref ref) {
    final argument = this.argument as String;
    return hostProgramTeamController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostProgramReport<ProgramStaffList> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostProgramReport<ProgramStaffList>>(
        value,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostProgramTeamControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostProgramTeamControllerHash() =>
    r'd38af834f427533a89f75f0baabcff747c9aeabd';

/// The team: the program and the live `programStaffViews` rows.

final class HostProgramTeamControllerFamily extends $Family
    with
        $FunctionalFamilyOverride<HostProgramReport<ProgramStaffList>, String> {
  HostProgramTeamControllerFamily._()
    : super(
        retry: null,
        name: r'hostProgramTeamControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The team: the program and the live `programStaffViews` rows.

  HostProgramTeamControllerProvider call(String programId) =>
      HostProgramTeamControllerProvider._(argument: programId, from: this);

  @override
  String toString() => r'hostProgramTeamControllerProvider';
}
