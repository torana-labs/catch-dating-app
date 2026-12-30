// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reviews_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(reviewsRepository)
final reviewsRepositoryProvider = ReviewsRepositoryProvider._();

final class ReviewsRepositoryProvider
    extends
        $FunctionalProvider<
          ReviewsRepository,
          ReviewsRepository,
          ReviewsRepository
        >
    with $Provider<ReviewsRepository> {
  ReviewsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reviewsRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reviewsRepositoryHash();

  @$internal
  @override
  $ProviderElement<ReviewsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ReviewsRepository create(Ref ref) {
    return reviewsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReviewsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReviewsRepository>(value),
    );
  }
}

String _$reviewsRepositoryHash() => r'52bee368d4158266dbf1c124ad53707143c1958b';

/// The event's published reviews plus the signed-in viewer's own review of
/// it, so an author whose review is pending or rejected still finds it on
/// the event page and edits it instead of trying to write a second one.

@ProviderFor(watchReviewsForEvent)
final watchReviewsForEventProvider = WatchReviewsForEventFamily._();

/// The event's published reviews plus the signed-in viewer's own review of
/// it, so an author whose review is pending or rejected still finds it on
/// the event page and edits it instead of trying to write a second one.

final class WatchReviewsForEventProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Review>>,
          List<Review>,
          Stream<List<Review>>
        >
    with $FutureModifier<List<Review>>, $StreamProvider<List<Review>> {
  /// The event's published reviews plus the signed-in viewer's own review of
  /// it, so an author whose review is pending or rejected still finds it on
  /// the event page and edits it instead of trying to write a second one.
  WatchReviewsForEventProvider._({
    required WatchReviewsForEventFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'watchReviewsForEventProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$watchReviewsForEventHash();

  @override
  String toString() {
    return r'watchReviewsForEventProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<Review>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<Review>> create(Ref ref) {
    final argument = this.argument as String;
    return watchReviewsForEvent(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WatchReviewsForEventProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$watchReviewsForEventHash() =>
    r'621030f2f57d49f5efa1e5acabc664bcd9dc016c';

/// The event's published reviews plus the signed-in viewer's own review of
/// it, so an author whose review is pending or rejected still finds it on
/// the event page and edits it instead of trying to write a second one.

final class WatchReviewsForEventFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<Review>>, String> {
  WatchReviewsForEventFamily._()
    : super(
        retry: null,
        name: r'watchReviewsForEventProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The event's published reviews plus the signed-in viewer's own review of
  /// it, so an author whose review is pending or rejected still finds it on
  /// the event page and edits it instead of trying to write a second one.

  WatchReviewsForEventProvider call(String eventId) =>
      WatchReviewsForEventProvider._(argument: eventId, from: this);

  @override
  String toString() => r'watchReviewsForEventProvider';
}

@ProviderFor(watchReviewsByUser)
final watchReviewsByUserProvider = WatchReviewsByUserFamily._();

final class WatchReviewsByUserProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Review>>,
          List<Review>,
          Stream<List<Review>>
        >
    with $FutureModifier<List<Review>>, $StreamProvider<List<Review>> {
  WatchReviewsByUserProvider._({
    required WatchReviewsByUserFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'watchReviewsByUserProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$watchReviewsByUserHash();

  @override
  String toString() {
    return r'watchReviewsByUserProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<Review>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<Review>> create(Ref ref) {
    final argument = this.argument as String;
    return watchReviewsByUser(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WatchReviewsByUserProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$watchReviewsByUserHash() =>
    r'825043f2c5c6f2b83717e2a2e2b5e25ee78696b2';

final class WatchReviewsByUserFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<Review>>, String> {
  WatchReviewsByUserFamily._()
    : super(
        retry: null,
        name: r'watchReviewsByUserProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  WatchReviewsByUserProvider call(String reviewerUserId) =>
      WatchReviewsByUserProvider._(argument: reviewerUserId, from: this);

  @override
  String toString() => r'watchReviewsByUserProvider';
}

/// The organizer's newest published reviews, up to
/// [ReadLimitPolicy.historyPage] of them.

@ProviderFor(watchReviewsForOrganizer)
final watchReviewsForOrganizerProvider = WatchReviewsForOrganizerFamily._();

/// The organizer's newest published reviews, up to
/// [ReadLimitPolicy.historyPage] of them.

final class WatchReviewsForOrganizerProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Review>>,
          List<Review>,
          Stream<List<Review>>
        >
    with $FutureModifier<List<Review>>, $StreamProvider<List<Review>> {
  /// The organizer's newest published reviews, up to
  /// [ReadLimitPolicy.historyPage] of them.
  WatchReviewsForOrganizerProvider._({
    required WatchReviewsForOrganizerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'watchReviewsForOrganizerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$watchReviewsForOrganizerHash();

  @override
  String toString() {
    return r'watchReviewsForOrganizerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<Review>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<Review>> create(Ref ref) {
    final argument = this.argument as String;
    return watchReviewsForOrganizer(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WatchReviewsForOrganizerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$watchReviewsForOrganizerHash() =>
    r'e04b376ae6913744b25c937c8a65e233651960b5';

/// The organizer's newest published reviews, up to
/// [ReadLimitPolicy.historyPage] of them.

final class WatchReviewsForOrganizerFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<Review>>, String> {
  WatchReviewsForOrganizerFamily._()
    : super(
        retry: null,
        name: r'watchReviewsForOrganizerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The organizer's newest published reviews, up to
  /// [ReadLimitPolicy.historyPage] of them.

  WatchReviewsForOrganizerProvider call(String organizerId) =>
      WatchReviewsForOrganizerProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'watchReviewsForOrganizerProvider';
}

@ProviderFor(watchReview)
final watchReviewProvider = WatchReviewFamily._();

final class WatchReviewProvider
    extends $FunctionalProvider<AsyncValue<Review?>, Review?, Stream<Review?>>
    with $FutureModifier<Review?>, $StreamProvider<Review?> {
  WatchReviewProvider._({
    required WatchReviewFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'watchReviewProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$watchReviewHash();

  @override
  String toString() {
    return r'watchReviewProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<Review?> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<Review?> create(Ref ref) {
    final argument = this.argument as String;
    return watchReview(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WatchReviewProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$watchReviewHash() => r'd18798b983eeb66d2b5b7c836c26d60e06f2d60a';

final class WatchReviewFamily extends $Family
    with $FunctionalFamilyOverride<Stream<Review?>, String> {
  WatchReviewFamily._()
    : super(
        retry: null,
        name: r'watchReviewProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  WatchReviewProvider call(String reviewId) =>
      WatchReviewProvider._(argument: reviewId, from: this);

  @override
  String toString() => r'watchReviewProvider';
}
