// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'request_answer_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Answers one event's requests to join by pile. It keeps itself alive until
/// everyone has a result, whichever page the host is on.

@ProviderFor(HostEventRequestAnswerController)
final hostEventRequestAnswerControllerProvider =
    HostEventRequestAnswerControllerFamily._();

/// Answers one event's requests to join by pile. It keeps itself alive until
/// everyone has a result, whichever page the host is on.
final class HostEventRequestAnswerControllerProvider
    extends
        $NotifierProvider<
          HostEventRequestAnswerController,
          HostApplicationAnswerState
        > {
  /// Answers one event's requests to join by pile. It keeps itself alive until
  /// everyone has a result, whichever page the host is on.
  HostEventRequestAnswerControllerProvider._({
    required HostEventRequestAnswerControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostEventRequestAnswerControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostEventRequestAnswerControllerHash();

  @override
  String toString() {
    return r'hostEventRequestAnswerControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  HostEventRequestAnswerController create() =>
      HostEventRequestAnswerController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostApplicationAnswerState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostApplicationAnswerState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostEventRequestAnswerControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostEventRequestAnswerControllerHash() =>
    r'5a7840ebacceca9cc12441ce884d5df7ec26540a';

/// Answers one event's requests to join by pile. It keeps itself alive until
/// everyone has a result, whichever page the host is on.

final class HostEventRequestAnswerControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostEventRequestAnswerController,
          HostApplicationAnswerState,
          HostApplicationAnswerState,
          HostApplicationAnswerState,
          String
        > {
  HostEventRequestAnswerControllerFamily._()
    : super(
        retry: null,
        name: r'hostEventRequestAnswerControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Answers one event's requests to join by pile. It keeps itself alive until
  /// everyone has a result, whichever page the host is on.

  HostEventRequestAnswerControllerProvider call(String eventId) =>
      HostEventRequestAnswerControllerProvider._(argument: eventId, from: this);

  @override
  String toString() => r'hostEventRequestAnswerControllerProvider';
}

/// Answers one event's requests to join by pile. It keeps itself alive until
/// everyone has a result, whichever page the host is on.

abstract class _$HostEventRequestAnswerController
    extends $Notifier<HostApplicationAnswerState> {
  late final _$args = ref.$arg as String;
  String get eventId => _$args;

  HostApplicationAnswerState build(String eventId);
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
    return element.handleCreate(ref, () => build(_$args));
  }
}
