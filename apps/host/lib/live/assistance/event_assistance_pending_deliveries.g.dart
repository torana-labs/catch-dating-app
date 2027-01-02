// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_assistance_pending_deliveries.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Messages whose handoff has no confirmed answer yet.

@ProviderFor(EventAssistancePendingDeliveries)
final eventAssistancePendingDeliveriesProvider =
    EventAssistancePendingDeliveriesProvider._();

/// Messages whose handoff has no confirmed answer yet.
final class EventAssistancePendingDeliveriesProvider
    extends
        $NotifierProvider<
          EventAssistancePendingDeliveries,
          Set<EventAssistanceDeliveryScope>
        > {
  /// Messages whose handoff has no confirmed answer yet.
  EventAssistancePendingDeliveriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventAssistancePendingDeliveriesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventAssistancePendingDeliveriesHash();

  @$internal
  @override
  EventAssistancePendingDeliveries create() =>
      EventAssistancePendingDeliveries();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<EventAssistanceDeliveryScope> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<EventAssistanceDeliveryScope>>(
        value,
      ),
    );
  }
}

String _$eventAssistancePendingDeliveriesHash() =>
    r'43989324697e002fcaa3c4ba54eb5870f56b143a';

/// Messages whose handoff has no confirmed answer yet.

abstract class _$EventAssistancePendingDeliveries
    extends $Notifier<Set<EventAssistanceDeliveryScope>> {
  Set<EventAssistanceDeliveryScope> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              Set<EventAssistanceDeliveryScope>,
              Set<EventAssistanceDeliveryScope>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                Set<EventAssistanceDeliveryScope>,
                Set<EventAssistanceDeliveryScope>
              >,
              Set<EventAssistanceDeliveryScope>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
