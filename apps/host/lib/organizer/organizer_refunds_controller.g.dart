// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'organizer_refunds_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// A refund comes due while Today or Sales is hidden, so every return reads
/// them again.

@ProviderFor(OrganizerRefundsController)
final organizerRefundsControllerProvider = OrganizerRefundsControllerFamily._();

/// A refund comes due while Today or Sales is hidden, so every return reads
/// them again.
final class OrganizerRefundsControllerProvider
    extends
        $AsyncNotifierProvider<
          OrganizerRefundsController,
          OrganizerRefundsState
        > {
  /// A refund comes due while Today or Sales is hidden, so every return reads
  /// them again.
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
    r'92d203d01805a869a7b35a53cd6e8d1290fce05d';

/// A refund comes due while Today or Sales is hidden, so every return reads
/// them again.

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

  /// A refund comes due while Today or Sales is hidden, so every return reads
  /// them again.

  OrganizerRefundsControllerProvider call(String organizerId) =>
      OrganizerRefundsControllerProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'organizerRefundsControllerProvider';
}

/// A refund comes due while Today or Sales is hidden, so every return reads
/// them again.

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
