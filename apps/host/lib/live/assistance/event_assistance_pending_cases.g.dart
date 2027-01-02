// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_assistance_pending_cases.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Help requests whose decision has no confirmed answer yet.

@ProviderFor(EventAssistancePendingCases)
final eventAssistancePendingCasesProvider =
    EventAssistancePendingCasesProvider._();

/// Help requests whose decision has no confirmed answer yet.
final class EventAssistancePendingCasesProvider
    extends
        $NotifierProvider<
          EventAssistancePendingCases,
          Set<EventAssistanceCaseScope>
        > {
  /// Help requests whose decision has no confirmed answer yet.
  EventAssistancePendingCasesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventAssistancePendingCasesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventAssistancePendingCasesHash();

  @$internal
  @override
  EventAssistancePendingCases create() => EventAssistancePendingCases();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<EventAssistanceCaseScope> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<EventAssistanceCaseScope>>(
        value,
      ),
    );
  }
}

String _$eventAssistancePendingCasesHash() =>
    r'bdfe5987f37edf41b85ec43c2bed61705a29063f';

/// Help requests whose decision has no confirmed answer yet.

abstract class _$EventAssistancePendingCases
    extends $Notifier<Set<EventAssistanceCaseScope>> {
  Set<EventAssistanceCaseScope> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              Set<EventAssistanceCaseScope>,
              Set<EventAssistanceCaseScope>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                Set<EventAssistanceCaseScope>,
                Set<EventAssistanceCaseScope>
              >,
              Set<EventAssistanceCaseScope>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
