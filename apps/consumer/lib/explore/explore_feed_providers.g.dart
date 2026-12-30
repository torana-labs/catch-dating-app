// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'explore_feed_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Shared wall-clock snapshot for one mounted Explore surface.
///
/// Keeping the query window and date-strip labels on the same provider avoids
/// midnight drift and gives capture/tests one explicit deterministic seam.
///
/// Deprecated alias of `appClockProvider`; 1.3b moves the callers and deletes
/// it. Not annotated `@Deprecated`, which would flag Widgetbook's callers.
///
/// It moves on when a guest comes back to a stale Explore, with the lists.

@ProviderFor(exploreDiscoveryReferenceNow)
final exploreDiscoveryReferenceNowProvider =
    ExploreDiscoveryReferenceNowProvider._();

/// Shared wall-clock snapshot for one mounted Explore surface.
///
/// Keeping the query window and date-strip labels on the same provider avoids
/// midnight drift and gives capture/tests one explicit deterministic seam.
///
/// Deprecated alias of `appClockProvider`; 1.3b moves the callers and deletes
/// it. Not annotated `@Deprecated`, which would flag Widgetbook's callers.
///
/// It moves on when a guest comes back to a stale Explore, with the lists.

final class ExploreDiscoveryReferenceNowProvider
    extends $FunctionalProvider<DateTime, DateTime, DateTime>
    with $Provider<DateTime> {
  /// Shared wall-clock snapshot for one mounted Explore surface.
  ///
  /// Keeping the query window and date-strip labels on the same provider avoids
  /// midnight drift and gives capture/tests one explicit deterministic seam.
  ///
  /// Deprecated alias of `appClockProvider`; 1.3b moves the callers and deletes
  /// it. Not annotated `@Deprecated`, which would flag Widgetbook's callers.
  ///
  /// It moves on when a guest comes back to a stale Explore, with the lists.
  ExploreDiscoveryReferenceNowProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'exploreDiscoveryReferenceNowProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$exploreDiscoveryReferenceNowHash();

  @$internal
  @override
  $ProviderElement<DateTime> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DateTime create(Ref ref) {
    return exploreDiscoveryReferenceNow(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime>(value),
    );
  }
}

String _$exploreDiscoveryReferenceNowHash() =>
    r'a11410bf8af0fe31ed9baf7722d5b8f2e81ed9a7';

@ProviderFor(exploreViewerCohortId)
final exploreViewerCohortIdProvider = ExploreViewerCohortIdProvider._();

final class ExploreViewerCohortIdProvider
    extends
        $FunctionalProvider<
          AsyncValue<String?>,
          AsyncValue<String?>,
          AsyncValue<String?>
        >
    with $Provider<AsyncValue<String?>> {
  ExploreViewerCohortIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'exploreViewerCohortIdProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$exploreViewerCohortIdHash();

  @$internal
  @override
  $ProviderElement<AsyncValue<String?>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<String?> create(Ref ref) {
    return exploreViewerCohortId(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<String?> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<String?>>(value),
    );
  }
}

String _$exploreViewerCohortIdHash() =>
    r'64043ba379df476dc5d53ecb74fa738f3fa29a17';

@ProviderFor(exploreFeedViewModel)
final exploreFeedViewModelProvider = ExploreFeedViewModelProvider._();

final class ExploreFeedViewModelProvider
    extends
        $FunctionalProvider<
          AsyncValue<ExploreFeedViewModel>,
          AsyncValue<ExploreFeedViewModel>,
          AsyncValue<ExploreFeedViewModel>
        >
    with $Provider<AsyncValue<ExploreFeedViewModel>> {
  ExploreFeedViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'exploreFeedViewModelProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$exploreFeedViewModelHash();

  @$internal
  @override
  $ProviderElement<AsyncValue<ExploreFeedViewModel>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<ExploreFeedViewModel> create(Ref ref) {
    return exploreFeedViewModel(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<ExploreFeedViewModel> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<ExploreFeedViewModel>>(
        value,
      ),
    );
  }
}

String _$exploreFeedViewModelHash() =>
    r'954ccc0509c1aec6721309fa0bc8e320c3be438b';

/// Explore's "For you" rail: upcoming events from the organisers the viewer
/// follows, ranked by the viewer's distance, pace, usual time of day and how
/// near they start. Empty for a signed-out viewer or one who follows nobody.

@ProviderFor(exploreRecommendations)
final exploreRecommendationsProvider = ExploreRecommendationsProvider._();

/// Explore's "For you" rail: upcoming events from the organisers the viewer
/// follows, ranked by the viewer's distance, pace, usual time of day and how
/// near they start. Empty for a signed-out viewer or one who follows nobody.

final class ExploreRecommendationsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<ExploreEventRecommendation>>,
          AsyncValue<List<ExploreEventRecommendation>>,
          AsyncValue<List<ExploreEventRecommendation>>
        >
    with $Provider<AsyncValue<List<ExploreEventRecommendation>>> {
  /// Explore's "For you" rail: upcoming events from the organisers the viewer
  /// follows, ranked by the viewer's distance, pace, usual time of day and how
  /// near they start. Empty for a signed-out viewer or one who follows nobody.
  ExploreRecommendationsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'exploreRecommendationsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$exploreRecommendationsHash();

  @$internal
  @override
  $ProviderElement<AsyncValue<List<ExploreEventRecommendation>>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<List<ExploreEventRecommendation>> create(Ref ref) {
    return exploreRecommendations(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(
    AsyncValue<List<ExploreEventRecommendation>> value,
  ) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<AsyncValue<List<ExploreEventRecommendation>>>(
            value,
          ),
    );
  }
}

String _$exploreRecommendationsHash() =>
    r'4e987ef026ce45346faf587371e1bd0d82c707d1';
