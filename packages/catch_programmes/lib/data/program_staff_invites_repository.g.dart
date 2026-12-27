// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'program_staff_invites_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(programStaffInvitesRepository)
final programStaffInvitesRepositoryProvider =
    ProgramStaffInvitesRepositoryProvider._();

final class ProgramStaffInvitesRepositoryProvider
    extends
        $FunctionalProvider<
          ProgramStaffInvitesRepository,
          ProgramStaffInvitesRepository,
          ProgramStaffInvitesRepository
        >
    with $Provider<ProgramStaffInvitesRepository> {
  ProgramStaffInvitesRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'programStaffInvitesRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$programStaffInvitesRepositoryHash();

  @$internal
  @override
  $ProviderElement<ProgramStaffInvitesRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ProgramStaffInvitesRepository create(Ref ref) {
    return programStaffInvitesRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ProgramStaffInvitesRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ProgramStaffInvitesRepository>(
        value,
      ),
    );
  }
}

String _$programStaffInvitesRepositoryHash() =>
    r'503398347556e7b80817467c105acaa5454945c9';

/// The invites waiting for the signed-in account. An account without a phone
/// number can't be invited, so it has none.

@ProviderFor(myProgramStaffInvites)
final myProgramStaffInvitesProvider = MyProgramStaffInvitesProvider._();

/// The invites waiting for the signed-in account. An account without a phone
/// number can't be invited, so it has none.

final class MyProgramStaffInvitesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<ProgramStaffInvite>>,
          List<ProgramStaffInvite>,
          Stream<List<ProgramStaffInvite>>
        >
    with
        $FutureModifier<List<ProgramStaffInvite>>,
        $StreamProvider<List<ProgramStaffInvite>> {
  /// The invites waiting for the signed-in account. An account without a phone
  /// number can't be invited, so it has none.
  MyProgramStaffInvitesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'myProgramStaffInvitesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$myProgramStaffInvitesHash();

  @$internal
  @override
  $StreamProviderElement<List<ProgramStaffInvite>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<ProgramStaffInvite>> create(Ref ref) {
    return myProgramStaffInvites(ref);
  }
}

String _$myProgramStaffInvitesHash() =>
    r'51154ba6c997b150029e2af684c615537ca955a4';

/// The program's pending invites, live, for its administrators.

@ProviderFor(programStaffInvites)
final programStaffInvitesProvider = ProgramStaffInvitesFamily._();

/// The program's pending invites, live, for its administrators.

final class ProgramStaffInvitesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<ProgramStaffInvite>>,
          List<ProgramStaffInvite>,
          Stream<List<ProgramStaffInvite>>
        >
    with
        $FutureModifier<List<ProgramStaffInvite>>,
        $StreamProvider<List<ProgramStaffInvite>> {
  /// The program's pending invites, live, for its administrators.
  ProgramStaffInvitesProvider._({
    required ProgramStaffInvitesFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'programStaffInvitesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$programStaffInvitesHash();

  @override
  String toString() {
    return r'programStaffInvitesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<ProgramStaffInvite>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<ProgramStaffInvite>> create(Ref ref) {
    final argument = this.argument as String;
    return programStaffInvites(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ProgramStaffInvitesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$programStaffInvitesHash() =>
    r'3aee5191c24dacc1f50dddcd9d86159ab08bfb7e';

/// The program's pending invites, live, for its administrators.

final class ProgramStaffInvitesFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<ProgramStaffInvite>>, String> {
  ProgramStaffInvitesFamily._()
    : super(
        retry: null,
        name: r'programStaffInvitesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The program's pending invites, live, for its administrators.

  ProgramStaffInvitesProvider call(String programId) =>
      ProgramStaffInvitesProvider._(argument: programId, from: this);

  @override
  String toString() => r'programStaffInvitesProvider';
}
