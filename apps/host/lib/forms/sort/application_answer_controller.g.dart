// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'application_answer_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Sends one form's piles: the people who are in first, then the ones who
/// are not, a lot at a time. It keeps itself alive until everyone has a
/// result, whichever page the host is on.

@ProviderFor(HostApplicationAnswerController)
final hostApplicationAnswerControllerProvider =
    HostApplicationAnswerControllerFamily._();

/// Sends one form's piles: the people who are in first, then the ones who
/// are not, a lot at a time. It keeps itself alive until everyone has a
/// result, whichever page the host is on.
final class HostApplicationAnswerControllerProvider
    extends
        $NotifierProvider<
          HostApplicationAnswerController,
          HostApplicationAnswerState
        > {
  /// Sends one form's piles: the people who are in first, then the ones who
  /// are not, a lot at a time. It keeps itself alive until everyone has a
  /// result, whichever page the host is on.
  HostApplicationAnswerControllerProvider._({
    required HostApplicationAnswerControllerFamily super.from,
    required ({String organizerId, String formId}) super.argument,
  }) : super(
         retry: null,
         name: r'hostApplicationAnswerControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostApplicationAnswerControllerHash();

  @override
  String toString() {
    return r'hostApplicationAnswerControllerProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  HostApplicationAnswerController create() => HostApplicationAnswerController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostApplicationAnswerState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostApplicationAnswerState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostApplicationAnswerControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostApplicationAnswerControllerHash() =>
    r'560071611600827c08c28831d40e85daf6a39be5';

/// Sends one form's piles: the people who are in first, then the ones who
/// are not, a lot at a time. It keeps itself alive until everyone has a
/// result, whichever page the host is on.

final class HostApplicationAnswerControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostApplicationAnswerController,
          HostApplicationAnswerState,
          HostApplicationAnswerState,
          HostApplicationAnswerState,
          ({String organizerId, String formId})
        > {
  HostApplicationAnswerControllerFamily._()
    : super(
        retry: null,
        name: r'hostApplicationAnswerControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Sends one form's piles: the people who are in first, then the ones who
  /// are not, a lot at a time. It keeps itself alive until everyone has a
  /// result, whichever page the host is on.

  HostApplicationAnswerControllerProvider call({
    required String organizerId,
    required String formId,
  }) => HostApplicationAnswerControllerProvider._(
    argument: (organizerId: organizerId, formId: formId),
    from: this,
  );

  @override
  String toString() => r'hostApplicationAnswerControllerProvider';
}

/// Sends one form's piles: the people who are in first, then the ones who
/// are not, a lot at a time. It keeps itself alive until everyone has a
/// result, whichever page the host is on.

abstract class _$HostApplicationAnswerController
    extends $Notifier<HostApplicationAnswerState> {
  late final _$args = ref.$arg as ({String organizerId, String formId});
  String get organizerId => _$args.organizerId;
  String get formId => _$args.formId;

  HostApplicationAnswerState build({
    required String organizerId,
    required String formId,
  });
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<HostApplicationAnswerState, HostApplicationAnswerState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                HostApplicationAnswerState,
                HostApplicationAnswerState
              >,
              HostApplicationAnswerState,
              Object?,
              Object?
            >;
    return element.handleCreate(
      ref,
      () => build(organizerId: _$args.organizerId, formId: _$args.formId),
    );
  }
}
