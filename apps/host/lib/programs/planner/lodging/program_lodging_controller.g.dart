// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_lodging_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The stay planner's one state owner, over `manageProgramLodging`.
///
/// Reads: `readSetup`, then `preview` once a setup exists; `destinations`,
/// `readMembership` and `resolveDates` on demand. Writes: `setup` (dates,
/// sharing parties, nesting, inventory and verified stay links),
/// `decideMembership`, `propose` (moving one party), `preview` with
/// `regenerate`, and the decisions `save` then `transition` (approve,
/// confirm a hotel, publish rooms to guests).
///
/// It fences every async result and keeps an uncertain decision verbatim
/// for its retry. Losing authority, expiry or disposal clears the private
/// planning data.

@ProviderFor(HostProgramLodgingController)
final hostProgramLodgingControllerProvider =
    HostProgramLodgingControllerFamily._();

/// The stay planner's one state owner, over `manageProgramLodging`.
///
/// Reads: `readSetup`, then `preview` once a setup exists; `destinations`,
/// `readMembership` and `resolveDates` on demand. Writes: `setup` (dates,
/// sharing parties, nesting, inventory and verified stay links),
/// `decideMembership`, `propose` (moving one party), `preview` with
/// `regenerate`, and the decisions `save` then `transition` (approve,
/// confirm a hotel, publish rooms to guests).
///
/// It fences every async result and keeps an uncertain decision verbatim
/// for its retry. Losing authority, expiry or disposal clears the private
/// planning data.
final class HostProgramLodgingControllerProvider
    extends
        $AsyncNotifierProvider<
          HostProgramLodgingController,
          HostProgramLodgingState
        > {
  /// The stay planner's one state owner, over `manageProgramLodging`.
  ///
  /// Reads: `readSetup`, then `preview` once a setup exists; `destinations`,
  /// `readMembership` and `resolveDates` on demand. Writes: `setup` (dates,
  /// sharing parties, nesting, inventory and verified stay links),
  /// `decideMembership`, `propose` (moving one party), `preview` with
  /// `regenerate`, and the decisions `save` then `transition` (approve,
  /// confirm a hotel, publish rooms to guests).
  ///
  /// It fences every async result and keeps an uncertain decision verbatim
  /// for its retry. Losing authority, expiry or disposal clears the private
  /// planning data.
  HostProgramLodgingControllerProvider._({
    required HostProgramLodgingControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostProgramLodgingControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostProgramLodgingControllerHash();

  @override
  String toString() {
    return r'hostProgramLodgingControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  HostProgramLodgingController create() => HostProgramLodgingController();

  @override
  bool operator ==(Object other) {
    return other is HostProgramLodgingControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostProgramLodgingControllerHash() =>
    r'01cf028fba4f58c2436466735ca3fa28394f0d60';

/// The stay planner's one state owner, over `manageProgramLodging`.
///
/// Reads: `readSetup`, then `preview` once a setup exists; `destinations`,
/// `readMembership` and `resolveDates` on demand. Writes: `setup` (dates,
/// sharing parties, nesting, inventory and verified stay links),
/// `decideMembership`, `propose` (moving one party), `preview` with
/// `regenerate`, and the decisions `save` then `transition` (approve,
/// confirm a hotel, publish rooms to guests).
///
/// It fences every async result and keeps an uncertain decision verbatim
/// for its retry. Losing authority, expiry or disposal clears the private
/// planning data.

final class HostProgramLodgingControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostProgramLodgingController,
          AsyncValue<HostProgramLodgingState>,
          HostProgramLodgingState,
          FutureOr<HostProgramLodgingState>,
          String
        > {
  HostProgramLodgingControllerFamily._()
    : super(
        retry: null,
        name: r'hostProgramLodgingControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The stay planner's one state owner, over `manageProgramLodging`.
  ///
  /// Reads: `readSetup`, then `preview` once a setup exists; `destinations`,
  /// `readMembership` and `resolveDates` on demand. Writes: `setup` (dates,
  /// sharing parties, nesting, inventory and verified stay links),
  /// `decideMembership`, `propose` (moving one party), `preview` with
  /// `regenerate`, and the decisions `save` then `transition` (approve,
  /// confirm a hotel, publish rooms to guests).
  ///
  /// It fences every async result and keeps an uncertain decision verbatim
  /// for its retry. Losing authority, expiry or disposal clears the private
  /// planning data.

  HostProgramLodgingControllerProvider call(String programId) =>
      HostProgramLodgingControllerProvider._(argument: programId, from: this);

  @override
  String toString() => r'hostProgramLodgingControllerProvider';
}

/// The stay planner's one state owner, over `manageProgramLodging`.
///
/// Reads: `readSetup`, then `preview` once a setup exists; `destinations`,
/// `readMembership` and `resolveDates` on demand. Writes: `setup` (dates,
/// sharing parties, nesting, inventory and verified stay links),
/// `decideMembership`, `propose` (moving one party), `preview` with
/// `regenerate`, and the decisions `save` then `transition` (approve,
/// confirm a hotel, publish rooms to guests).
///
/// It fences every async result and keeps an uncertain decision verbatim
/// for its retry. Losing authority, expiry or disposal clears the private
/// planning data.

abstract class _$HostProgramLodgingController
    extends $AsyncNotifier<HostProgramLodgingState> {
  late final _$args = ref.$arg as String;
  String get programId => _$args;

  FutureOr<HostProgramLodgingState> build(String programId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<HostProgramLodgingState>,
              HostProgramLodgingState
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<HostProgramLodgingState>,
                HostProgramLodgingState
              >,
              AsyncValue<HostProgramLodgingState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
