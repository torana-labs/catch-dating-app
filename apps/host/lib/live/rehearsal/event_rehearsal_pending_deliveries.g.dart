// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_rehearsal_pending_deliveries.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Practice messages whose handoff has no confirmed answer yet.

@ProviderFor(EventRehearsalPendingDeliveries)
final eventRehearsalPendingDeliveriesProvider =
    EventRehearsalPendingDeliveriesProvider._();

/// Practice messages whose handoff has no confirmed answer yet.
final class EventRehearsalPendingDeliveriesProvider
    extends
        $NotifierProvider<
          EventRehearsalPendingDeliveries,
          Set<RehearsalDeliveryScope>
        > {
  /// Practice messages whose handoff has no confirmed answer yet.
  EventRehearsalPendingDeliveriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventRehearsalPendingDeliveriesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventRehearsalPendingDeliveriesHash();

  @$internal
  @override
  EventRehearsalPendingDeliveries create() => EventRehearsalPendingDeliveries();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<RehearsalDeliveryScope> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<RehearsalDeliveryScope>>(value),
    );
  }
}

String _$eventRehearsalPendingDeliveriesHash() =>
    r'7d754d28d31b347e1190628ca9b3e119f5684b05';

/// Practice messages whose handoff has no confirmed answer yet.

abstract class _$EventRehearsalPendingDeliveries
    extends $Notifier<Set<RehearsalDeliveryScope>> {
  Set<RehearsalDeliveryScope> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<Set<RehearsalDeliveryScope>, Set<RehearsalDeliveryScope>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                Set<RehearsalDeliveryScope>,
                Set<RehearsalDeliveryScope>
              >,
              Set<RehearsalDeliveryScope>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
