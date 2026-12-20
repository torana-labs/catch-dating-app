// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_run_questions_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Saves the running questions a run asks at booking, with the same profile
/// write as onboarding's run-preferences step: the answers stay on the
/// profile, so the next run is already filled in.

@ProviderFor(EventRunQuestionsController)
final eventRunQuestionsControllerProvider =
    EventRunQuestionsControllerProvider._();

/// Saves the running questions a run asks at booking, with the same profile
/// write as onboarding's run-preferences step: the answers stay on the
/// profile, so the next run is already filled in.
final class EventRunQuestionsControllerProvider
    extends $NotifierProvider<EventRunQuestionsController, void> {
  /// Saves the running questions a run asks at booking, with the same profile
  /// write as onboarding's run-preferences step: the answers stay on the
  /// profile, so the next run is already filled in.
  EventRunQuestionsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventRunQuestionsControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventRunQuestionsControllerHash();

  @$internal
  @override
  EventRunQuestionsController create() => EventRunQuestionsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$eventRunQuestionsControllerHash() =>
    r'd7a91ccd49eabd707765a14953ee6c4678bca31f';

/// Saves the running questions a run asks at booking, with the same profile
/// write as onboarding's run-preferences step: the answers stay on the
/// profile, so the next run is already filled in.

abstract class _$EventRunQuestionsController extends $Notifier<void> {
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
