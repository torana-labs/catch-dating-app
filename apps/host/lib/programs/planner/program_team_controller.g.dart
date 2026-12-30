// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_team_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The team: the program, the live `programStaffViews` rows and the pending
/// invites. It waits for both lists, so nobody looks uninvited while theirs is
/// loading. Invites that fail don't hide the team; the page says so instead.

@ProviderFor(hostProgramTeamController)
final hostProgramTeamControllerProvider = HostProgramTeamControllerFamily._();

/// The team: the program, the live `programStaffViews` rows and the pending
/// invites. It waits for both lists, so nobody looks uninvited while theirs is
/// loading. Invites that fail don't hide the team; the page says so instead.

final class HostProgramTeamControllerProvider
    extends
        $FunctionalProvider<
          HostProgramReport<HostProgramTeam>,
          HostProgramReport<HostProgramTeam>,
          HostProgramReport<HostProgramTeam>
        >
    with $Provider<HostProgramReport<HostProgramTeam>> {
  /// The team: the program, the live `programStaffViews` rows and the pending
  /// invites. It waits for both lists, so nobody looks uninvited while theirs is
  /// loading. Invites that fail don't hide the team; the page says so instead.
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
  $ProviderElement<HostProgramReport<HostProgramTeam>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostProgramReport<HostProgramTeam> create(Ref ref) {
    final argument = this.argument as String;
    return hostProgramTeamController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostProgramReport<HostProgramTeam> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostProgramReport<HostProgramTeam>>(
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
    r'db440655782b82d89dd9fb1eb5e54a61fe3b0ef1';

/// The team: the program, the live `programStaffViews` rows and the pending
/// invites. It waits for both lists, so nobody looks uninvited while theirs is
/// loading. Invites that fail don't hide the team; the page says so instead.

final class HostProgramTeamControllerFamily extends $Family
    with $FunctionalFamilyOverride<HostProgramReport<HostProgramTeam>, String> {
  HostProgramTeamControllerFamily._()
    : super(
        retry: null,
        name: r'hostProgramTeamControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The team: the program, the live `programStaffViews` rows and the pending
  /// invites. It waits for both lists, so nobody looks uninvited while theirs is
  /// loading. Invites that fail don't hide the team; the page says so instead.

  HostProgramTeamControllerProvider call(String programId) =>
      HostProgramTeamControllerProvider._(argument: programId, from: this);

  @override
  String toString() => r'hostProgramTeamControllerProvider';
}
