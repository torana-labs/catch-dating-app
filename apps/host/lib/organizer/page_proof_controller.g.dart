// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'page_proof_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(OrganizerPageProofController)
final organizerPageProofControllerProvider =
    OrganizerPageProofControllerFamily._();

final class OrganizerPageProofControllerProvider
    extends
        $AsyncNotifierProvider<
          OrganizerPageProofController,
          OrganizerPageProofState
        > {
  OrganizerPageProofControllerProvider._({
    required OrganizerPageProofControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'organizerPageProofControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$organizerPageProofControllerHash();

  @override
  String toString() {
    return r'organizerPageProofControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  OrganizerPageProofController create() => OrganizerPageProofController();

  @override
  bool operator ==(Object other) {
    return other is OrganizerPageProofControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$organizerPageProofControllerHash() =>
    r'6336f25994ab92ea4f10a60fe1477d78c355b1e0';

final class OrganizerPageProofControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          OrganizerPageProofController,
          AsyncValue<OrganizerPageProofState>,
          OrganizerPageProofState,
          FutureOr<OrganizerPageProofState>,
          String
        > {
  OrganizerPageProofControllerFamily._()
    : super(
        retry: null,
        name: r'organizerPageProofControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  OrganizerPageProofControllerProvider call(String organizerId) =>
      OrganizerPageProofControllerProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'organizerPageProofControllerProvider';
}

abstract class _$OrganizerPageProofController
    extends $AsyncNotifier<OrganizerPageProofState> {
  late final _$args = ref.$arg as String;
  String get organizerId => _$args;

  FutureOr<OrganizerPageProofState> build(String organizerId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<OrganizerPageProofState>,
              OrganizerPageProofState
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<OrganizerPageProofState>,
                OrganizerPageProofState
              >,
              AsyncValue<OrganizerPageProofState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
