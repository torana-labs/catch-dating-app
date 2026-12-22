// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_detail_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// **Pattern D: View-model provider**
///
/// Watches several stream/future providers and combines them into one
/// [AsyncValue] via [buildEventDetailViewModel]. Each input is individually
/// checked for loading/error so the combined result is [AsyncError] if any
/// input fails or [AsyncLoading] if any input is still loading.
///
/// **When to use this pattern:** Screens that need data from multiple
/// independent sources and want a single `.when(loading:error:data:)` call
/// instead of managing multiple async states.
///
/// A guest reads the published page record. The Host app opens the same screen
/// as a preview and reads the page as publishing now would build it, so a
/// draft shows there first; [draftOf] names its organizer, which a guest-safe
/// read of a draft event does not.

@ProviderFor(eventDetailViewModel)
final eventDetailViewModelProvider = EventDetailViewModelFamily._();

/// **Pattern D: View-model provider**
///
/// Watches several stream/future providers and combines them into one
/// [AsyncValue] via [buildEventDetailViewModel]. Each input is individually
/// checked for loading/error so the combined result is [AsyncError] if any
/// input fails or [AsyncLoading] if any input is still loading.
///
/// **When to use this pattern:** Screens that need data from multiple
/// independent sources and want a single `.when(loading:error:data:)` call
/// instead of managing multiple async states.
///
/// A guest reads the published page record. The Host app opens the same screen
/// as a preview and reads the page as publishing now would build it, so a
/// draft shows there first; [draftOf] names its organizer, which a guest-safe
/// read of a draft event does not.

final class EventDetailViewModelProvider
    extends
        $FunctionalProvider<
          AsyncValue<EventDetailViewModel?>,
          AsyncValue<EventDetailViewModel?>,
          AsyncValue<EventDetailViewModel?>
        >
    with $Provider<AsyncValue<EventDetailViewModel?>> {
  /// **Pattern D: View-model provider**
  ///
  /// Watches several stream/future providers and combines them into one
  /// [AsyncValue] via [buildEventDetailViewModel]. Each input is individually
  /// checked for loading/error so the combined result is [AsyncError] if any
  /// input fails or [AsyncLoading] if any input is still loading.
  ///
  /// **When to use this pattern:** Screens that need data from multiple
  /// independent sources and want a single `.when(loading:error:data:)` call
  /// instead of managing multiple async states.
  ///
  /// A guest reads the published page record. The Host app opens the same screen
  /// as a preview and reads the page as publishing now would build it, so a
  /// draft shows there first; [draftOf] names its organizer, which a guest-safe
  /// read of a draft event does not.
  EventDetailViewModelProvider._({
    required EventDetailViewModelFamily super.from,
    required (String, {String? draftOf}) super.argument,
  }) : super(
         retry: null,
         name: r'eventDetailViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$eventDetailViewModelHash();

  @override
  String toString() {
    return r'eventDetailViewModelProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<AsyncValue<EventDetailViewModel?>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<EventDetailViewModel?> create(Ref ref) {
    final argument = this.argument as (String, {String? draftOf});
    return eventDetailViewModel(ref, argument.$1, draftOf: argument.draftOf);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<EventDetailViewModel?> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<EventDetailViewModel?>>(
        value,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EventDetailViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$eventDetailViewModelHash() =>
    r'389715feab42f8358f97eca758a3d1138756582c';

/// **Pattern D: View-model provider**
///
/// Watches several stream/future providers and combines them into one
/// [AsyncValue] via [buildEventDetailViewModel]. Each input is individually
/// checked for loading/error so the combined result is [AsyncError] if any
/// input fails or [AsyncLoading] if any input is still loading.
///
/// **When to use this pattern:** Screens that need data from multiple
/// independent sources and want a single `.when(loading:error:data:)` call
/// instead of managing multiple async states.
///
/// A guest reads the published page record. The Host app opens the same screen
/// as a preview and reads the page as publishing now would build it, so a
/// draft shows there first; [draftOf] names its organizer, which a guest-safe
/// read of a draft event does not.

final class EventDetailViewModelFamily extends $Family
    with
        $FunctionalFamilyOverride<
          AsyncValue<EventDetailViewModel?>,
          (String, {String? draftOf})
        > {
  EventDetailViewModelFamily._()
    : super(
        retry: null,
        name: r'eventDetailViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// **Pattern D: View-model provider**
  ///
  /// Watches several stream/future providers and combines them into one
  /// [AsyncValue] via [buildEventDetailViewModel]. Each input is individually
  /// checked for loading/error so the combined result is [AsyncError] if any
  /// input fails or [AsyncLoading] if any input is still loading.
  ///
  /// **When to use this pattern:** Screens that need data from multiple
  /// independent sources and want a single `.when(loading:error:data:)` call
  /// instead of managing multiple async states.
  ///
  /// A guest reads the published page record. The Host app opens the same screen
  /// as a preview and reads the page as publishing now would build it, so a
  /// draft shows there first; [draftOf] names its organizer, which a guest-safe
  /// read of a draft event does not.

  EventDetailViewModelProvider call(String eventId, {String? draftOf}) =>
      EventDetailViewModelProvider._(
        argument: (eventId, draftOf: draftOf),
        from: this,
      );

  @override
  String toString() => r'eventDetailViewModelProvider';
}
