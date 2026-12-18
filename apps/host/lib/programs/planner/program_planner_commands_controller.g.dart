// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_planner_commands_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The planner's own commands: branding, links, messages, guest IDs, photos
/// and vendor bills. Planner screens go through this controller rather than
/// reaching into the program repositories, as the setup screens go through
/// `ProgramWorkspaceController`.

@ProviderFor(HostProgramPlannerCommands)
final hostProgramPlannerCommandsProvider =
    HostProgramPlannerCommandsProvider._();

/// The planner's own commands: branding, links, messages, guest IDs, photos
/// and vendor bills. Planner screens go through this controller rather than
/// reaching into the program repositories, as the setup screens go through
/// `ProgramWorkspaceController`.
final class HostProgramPlannerCommandsProvider
    extends $NotifierProvider<HostProgramPlannerCommands, void> {
  /// The planner's own commands: branding, links, messages, guest IDs, photos
  /// and vendor bills. Planner screens go through this controller rather than
  /// reaching into the program repositories, as the setup screens go through
  /// `ProgramWorkspaceController`.
  HostProgramPlannerCommandsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostProgramPlannerCommandsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostProgramPlannerCommandsHash();

  @$internal
  @override
  HostProgramPlannerCommands create() => HostProgramPlannerCommands();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$hostProgramPlannerCommandsHash() =>
    r'e2de81c2b6d0b38147824557f9ef811691ac112e';

/// The planner's own commands: branding, links, messages, guest IDs, photos
/// and vendor bills. Planner screens go through this controller rather than
/// reaching into the program repositories, as the setup screens go through
/// `ProgramWorkspaceController`.

abstract class _$HostProgramPlannerCommands extends $Notifier<void> {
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
