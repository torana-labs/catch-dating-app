// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'organizer_refunds_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(OrganizerRefundsController)
final organizerRefundsControllerProvider = OrganizerRefundsControllerFamily._();

final class OrganizerRefundsControllerProvider
    extends
        $AsyncNotifierProvider<
          OrganizerRefundsController,
          OrganizerRefundsState
        > {
  OrganizerRefundsControllerProvider._({
    required OrganizerRefundsControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'organizerRefundsControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$organizerRefundsControllerHash();

  @override
  String toString() {
    return r'organizerRefundsControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  OrganizerRefundsController create() => OrganizerRefundsController();

  @override
  bool operator ==(Object other) {
    return other is OrganizerRefundsControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$organizerRefundsControllerHash() =>
    r'e8cab9b2cf13fab6624373b11968f6d039cf43c8';

final class OrganizerRefundsControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          OrganizerRefundsController,
          AsyncValue<OrganizerRefundsState>,
          OrganizerRefundsState,
          FutureOr<OrganizerRefundsState>,
          String
        > {
  OrganizerRefundsControllerFamily._()
    : super(
        retry: null,
        name: r'organizerRefundsControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  OrganizerRefundsControllerProvider call(String organizerId) =>
      OrganizerRefundsControllerProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'organizerRefundsControllerProvider';
}

abstract class _$OrganizerRefundsController
    extends $AsyncNotifier<OrganizerRefundsState> {
  late final _$args = ref.$arg as String;
  String get organizerId => _$args;

  FutureOr<OrganizerRefundsState> build(String organizerId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<OrganizerRefundsState>, OrganizerRefundsState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<OrganizerRefundsState>,
                OrganizerRefundsState
              >,
              AsyncValue<OrganizerRefundsState>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
