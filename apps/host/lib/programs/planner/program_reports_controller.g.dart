// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_reports_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Attendance: the program (for names) and `getProgramAttendanceReport`.

@ProviderFor(hostProgramAttendanceController)
final hostProgramAttendanceControllerProvider =
    HostProgramAttendanceControllerFamily._();

/// Attendance: the program (for names) and `getProgramAttendanceReport`.

final class HostProgramAttendanceControllerProvider
    extends
        $FunctionalProvider<
          HostProgramReport<ProgramAttendanceReport>,
          HostProgramReport<ProgramAttendanceReport>,
          HostProgramReport<ProgramAttendanceReport>
        >
    with $Provider<HostProgramReport<ProgramAttendanceReport>> {
  /// Attendance: the program (for names) and `getProgramAttendanceReport`.
  HostProgramAttendanceControllerProvider._({
    required HostProgramAttendanceControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostProgramAttendanceControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostProgramAttendanceControllerHash();

  @override
  String toString() {
    return r'hostProgramAttendanceControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostProgramReport<ProgramAttendanceReport>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostProgramReport<ProgramAttendanceReport> create(Ref ref) {
    final argument = this.argument as String;
    return hostProgramAttendanceController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostProgramReport<ProgramAttendanceReport> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<HostProgramReport<ProgramAttendanceReport>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostProgramAttendanceControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostProgramAttendanceControllerHash() =>
    r'3316bc686ab8479b2a406cf1850abaaaaf025449';

/// Attendance: the program (for names) and `getProgramAttendanceReport`.

final class HostProgramAttendanceControllerFamily extends $Family
    with
        $FunctionalFamilyOverride<
          HostProgramReport<ProgramAttendanceReport>,
          String
        > {
  HostProgramAttendanceControllerFamily._()
    : super(
        retry: null,
        name: r'hostProgramAttendanceControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Attendance: the program (for names) and `getProgramAttendanceReport`.

  HostProgramAttendanceControllerProvider call(String programId) =>
      HostProgramAttendanceControllerProvider._(
        argument: programId,
        from: this,
      );

  @override
  String toString() => r'hostProgramAttendanceControllerProvider';
}

/// The trip ledger: the program and the live trips.

@ProviderFor(hostProgramTripsController)
final hostProgramTripsControllerProvider = HostProgramTripsControllerFamily._();

/// The trip ledger: the program and the live trips.

final class HostProgramTripsControllerProvider
    extends
        $FunctionalProvider<
          HostProgramReport<ProgramTripList>,
          HostProgramReport<ProgramTripList>,
          HostProgramReport<ProgramTripList>
        >
    with $Provider<HostProgramReport<ProgramTripList>> {
  /// The trip ledger: the program and the live trips.
  HostProgramTripsControllerProvider._({
    required HostProgramTripsControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostProgramTripsControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostProgramTripsControllerHash();

  @override
  String toString() {
    return r'hostProgramTripsControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostProgramReport<ProgramTripList>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostProgramReport<ProgramTripList> create(Ref ref) {
    final argument = this.argument as String;
    return hostProgramTripsController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostProgramReport<ProgramTripList> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostProgramReport<ProgramTripList>>(
        value,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostProgramTripsControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostProgramTripsControllerHash() =>
    r'92d2130c87b19028c7f3fde61c6f42a437c4e23e';

/// The trip ledger: the program and the live trips.

final class HostProgramTripsControllerFamily extends $Family
    with $FunctionalFamilyOverride<HostProgramReport<ProgramTripList>, String> {
  HostProgramTripsControllerFamily._()
    : super(
        retry: null,
        name: r'hostProgramTripsControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The trip ledger: the program and the live trips.

  HostProgramTripsControllerProvider call(String programId) =>
      HostProgramTripsControllerProvider._(argument: programId, from: this);

  @override
  String toString() => r'hostProgramTripsControllerProvider';
}

/// The counts-only share view: the work access (title, dates and
/// function names, which a family viewer may read) and
/// `getProgramStakeholderCounts`.

@ProviderFor(hostProgramShareController)
final hostProgramShareControllerProvider = HostProgramShareControllerFamily._();

/// The counts-only share view: the work access (title, dates and
/// function names, which a family viewer may read) and
/// `getProgramStakeholderCounts`.

final class HostProgramShareControllerProvider
    extends
        $FunctionalProvider<
          HostProgramShareState,
          HostProgramShareState,
          HostProgramShareState
        >
    with $Provider<HostProgramShareState> {
  /// The counts-only share view: the work access (title, dates and
  /// function names, which a family viewer may read) and
  /// `getProgramStakeholderCounts`.
  HostProgramShareControllerProvider._({
    required HostProgramShareControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostProgramShareControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostProgramShareControllerHash();

  @override
  String toString() {
    return r'hostProgramShareControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostProgramShareState> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostProgramShareState create(Ref ref) {
    final argument = this.argument as String;
    return hostProgramShareController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostProgramShareState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostProgramShareState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostProgramShareControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostProgramShareControllerHash() =>
    r'ca30a992e37bf007670c4d20f321b107bd819a44';

/// The counts-only share view: the work access (title, dates and
/// function names, which a family viewer may read) and
/// `getProgramStakeholderCounts`.

final class HostProgramShareControllerFamily extends $Family
    with $FunctionalFamilyOverride<HostProgramShareState, String> {
  HostProgramShareControllerFamily._()
    : super(
        retry: null,
        name: r'hostProgramShareControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The counts-only share view: the work access (title, dates and
  /// function names, which a family viewer may read) and
  /// `getProgramStakeholderCounts`.

  HostProgramShareControllerProvider call(String programId) =>
      HostProgramShareControllerProvider._(argument: programId, from: this);

  @override
  String toString() => r'hostProgramShareControllerProvider';
}
