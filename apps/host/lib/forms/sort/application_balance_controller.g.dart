// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'application_balance_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Everyone the count beside one form's piles covers, read when the page
/// opens and again when people come or go. The answers stay on this page:
/// the server keeps no copy of them for counting.

@ProviderFor(HostApplicationBalanceController)
final hostApplicationBalanceControllerProvider =
    HostApplicationBalanceControllerFamily._();

/// Everyone the count beside one form's piles covers, read when the page
/// opens and again when people come or go. The answers stay on this page:
/// the server keeps no copy of them for counting.
final class HostApplicationBalanceControllerProvider
    extends
        $AsyncNotifierProvider<
          HostApplicationBalanceController,
          HostApplicationBalanceRead
        > {
  /// Everyone the count beside one form's piles covers, read when the page
  /// opens and again when people come or go. The answers stay on this page:
  /// the server keeps no copy of them for counting.
  HostApplicationBalanceControllerProvider._({
    required HostApplicationBalanceControllerFamily super.from,
    required ({String organizerId, String formId}) super.argument,
  }) : super(
         retry: null,
         name: r'hostApplicationBalanceControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostApplicationBalanceControllerHash();

  @override
  String toString() {
    return r'hostApplicationBalanceControllerProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  HostApplicationBalanceController create() =>
      HostApplicationBalanceController();

  @override
  bool operator ==(Object other) {
    return other is HostApplicationBalanceControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostApplicationBalanceControllerHash() =>
    r'dde4fa5945e312454c6554bf3b261c9256e05a71';

/// Everyone the count beside one form's piles covers, read when the page
/// opens and again when people come or go. The answers stay on this page:
/// the server keeps no copy of them for counting.

final class HostApplicationBalanceControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostApplicationBalanceController,
          AsyncValue<HostApplicationBalanceRead>,
          HostApplicationBalanceRead,
          FutureOr<HostApplicationBalanceRead>,
          ({String organizerId, String formId})
        > {
  HostApplicationBalanceControllerFamily._()
    : super(
        retry: null,
        name: r'hostApplicationBalanceControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Everyone the count beside one form's piles covers, read when the page
  /// opens and again when people come or go. The answers stay on this page:
  /// the server keeps no copy of them for counting.

  HostApplicationBalanceControllerProvider call({
    required String organizerId,
    required String formId,
  }) => HostApplicationBalanceControllerProvider._(
    argument: (organizerId: organizerId, formId: formId),
    from: this,
  );

  @override
  String toString() => r'hostApplicationBalanceControllerProvider';
}

/// Everyone the count beside one form's piles covers, read when the page
/// opens and again when people come or go. The answers stay on this page:
/// the server keeps no copy of them for counting.

abstract class _$HostApplicationBalanceController
    extends $AsyncNotifier<HostApplicationBalanceRead> {
  late final _$args = ref.$arg as ({String organizerId, String formId});
  String get organizerId => _$args.organizerId;
  String get formId => _$args.formId;

  FutureOr<HostApplicationBalanceRead> build({
    required String organizerId,
    required String formId,
  });
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<HostApplicationBalanceRead>,
              HostApplicationBalanceRead
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<HostApplicationBalanceRead>,
                HostApplicationBalanceRead
              >,
              AsyncValue<HostApplicationBalanceRead>,
              Object?,
              Object?
            >;
    return element.handleCreate(
      ref,
      () => build(organizerId: _$args.organizerId, formId: _$args.formId),
    );
  }
}
