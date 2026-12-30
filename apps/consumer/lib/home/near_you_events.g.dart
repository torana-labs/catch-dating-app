// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'near_you_events.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// What to offer on a page that has nothing of its own: this week's events in
/// [marketId], else in the guest's own city, else in the city Explore shows.
///
/// It is the read behind Home's "This week near you", so a page opened from
/// Home shares its cache.

@ProviderFor(nearYouEvents)
final nearYouEventsProvider = NearYouEventsFamily._();

/// What to offer on a page that has nothing of its own: this week's events in
/// [marketId], else in the guest's own city, else in the city Explore shows.
///
/// It is the read behind Home's "This week near you", so a page opened from
/// Home shares its cache.

final class NearYouEventsProvider
    extends $FunctionalProvider<NearYouEvents, NearYouEvents, NearYouEvents>
    with $Provider<NearYouEvents> {
  /// What to offer on a page that has nothing of its own: this week's events in
  /// [marketId], else in the guest's own city, else in the city Explore shows.
  ///
  /// It is the read behind Home's "This week near you", so a page opened from
  /// Home shares its cache.
  NearYouEventsProvider._({
    required NearYouEventsFamily super.from,
    required String? super.argument,
  }) : super(
         retry: null,
         name: r'nearYouEventsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$nearYouEventsHash();

  @override
  String toString() {
    return r'nearYouEventsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<NearYouEvents> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  NearYouEvents create(Ref ref) {
    final argument = this.argument as String?;
    return nearYouEvents(ref, marketId: argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NearYouEvents value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NearYouEvents>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NearYouEventsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$nearYouEventsHash() => r'c767c03ed3fdb393b814e8d980cefd7e0c1a2f30';

/// What to offer on a page that has nothing of its own: this week's events in
/// [marketId], else in the guest's own city, else in the city Explore shows.
///
/// It is the read behind Home's "This week near you", so a page opened from
/// Home shares its cache.

final class NearYouEventsFamily extends $Family
    with $FunctionalFamilyOverride<NearYouEvents, String?> {
  NearYouEventsFamily._()
    : super(
        retry: null,
        name: r'nearYouEventsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What to offer on a page that has nothing of its own: this week's events in
  /// [marketId], else in the guest's own city, else in the city Explore shows.
  ///
  /// It is the read behind Home's "This week near you", so a page opened from
  /// Home shares its cache.

  NearYouEventsProvider call({String? marketId}) =>
      NearYouEventsProvider._(argument: marketId, from: this);

  @override
  String toString() => r'nearYouEventsProvider';
}
