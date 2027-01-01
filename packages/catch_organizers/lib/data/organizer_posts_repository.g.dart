// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'organizer_posts_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(organizerPostsRepository)
final organizerPostsRepositoryProvider = OrganizerPostsRepositoryProvider._();

final class OrganizerPostsRepositoryProvider
    extends
        $FunctionalProvider<
          OrganizerPostsRepository,
          OrganizerPostsRepository,
          OrganizerPostsRepository
        >
    with $Provider<OrganizerPostsRepository> {
  OrganizerPostsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'organizerPostsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$organizerPostsRepositoryHash();

  @$internal
  @override
  $ProviderElement<OrganizerPostsRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  OrganizerPostsRepository create(Ref ref) {
    return organizerPostsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OrganizerPostsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OrganizerPostsRepository>(value),
    );
  }
}

String _$organizerPostsRepositoryHash() =>
    r'1cb9c7c18e041fb2bbb46a082d7630c69715839f';

@ProviderFor(watchOrganizerPostRemainingWeeklyQuota)
final watchOrganizerPostRemainingWeeklyQuotaProvider =
    WatchOrganizerPostRemainingWeeklyQuotaFamily._();

final class WatchOrganizerPostRemainingWeeklyQuotaProvider
    extends $FunctionalProvider<AsyncValue<int>, int, Stream<int>>
    with $FutureModifier<int>, $StreamProvider<int> {
  WatchOrganizerPostRemainingWeeklyQuotaProvider._({
    required WatchOrganizerPostRemainingWeeklyQuotaFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'watchOrganizerPostRemainingWeeklyQuotaProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() =>
      _$watchOrganizerPostRemainingWeeklyQuotaHash();

  @override
  String toString() {
    return r'watchOrganizerPostRemainingWeeklyQuotaProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<int> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<int> create(Ref ref) {
    final argument = this.argument as String;
    return watchOrganizerPostRemainingWeeklyQuota(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WatchOrganizerPostRemainingWeeklyQuotaProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$watchOrganizerPostRemainingWeeklyQuotaHash() =>
    r'3d5bc8dc7c0776545be102e4c949f085b1a835ae';

final class WatchOrganizerPostRemainingWeeklyQuotaFamily extends $Family
    with $FunctionalFamilyOverride<Stream<int>, String> {
  WatchOrganizerPostRemainingWeeklyQuotaFamily._()
    : super(
        retry: null,
        name: r'watchOrganizerPostRemainingWeeklyQuotaProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  WatchOrganizerPostRemainingWeeklyQuotaProvider call(String organizerId) =>
      WatchOrganizerPostRemainingWeeklyQuotaProvider._(
        argument: organizerId,
        from: this,
      );

  @override
  String toString() => r'watchOrganizerPostRemainingWeeklyQuotaProvider';
}

/// How much [organizerId] may still send to followers.

@ProviderFor(followerUpdateAllowance)
final followerUpdateAllowanceProvider = FollowerUpdateAllowanceFamily._();

/// How much [organizerId] may still send to followers.

final class FollowerUpdateAllowanceProvider
    extends
        $FunctionalProvider<
          AsyncValue<FollowerUpdateAllowance?>,
          FollowerUpdateAllowance?,
          FutureOr<FollowerUpdateAllowance?>
        >
    with
        $FutureModifier<FollowerUpdateAllowance?>,
        $FutureProvider<FollowerUpdateAllowance?> {
  /// How much [organizerId] may still send to followers.
  FollowerUpdateAllowanceProvider._({
    required FollowerUpdateAllowanceFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'followerUpdateAllowanceProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$followerUpdateAllowanceHash();

  @override
  String toString() {
    return r'followerUpdateAllowanceProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<FollowerUpdateAllowance?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<FollowerUpdateAllowance?> create(Ref ref) {
    final argument = this.argument as String;
    return followerUpdateAllowance(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is FollowerUpdateAllowanceProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$followerUpdateAllowanceHash() =>
    r'da4cfdf5ff60114c58c72147a8c072a6c6869445';

/// How much [organizerId] may still send to followers.

final class FollowerUpdateAllowanceFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<FollowerUpdateAllowance?>, String> {
  FollowerUpdateAllowanceFamily._()
    : super(
        retry: null,
        name: r'followerUpdateAllowanceProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// How much [organizerId] may still send to followers.

  FollowerUpdateAllowanceProvider call(String organizerId) =>
      FollowerUpdateAllowanceProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'followerUpdateAllowanceProvider';
}

/// The words of [organizerId]'s follower updates by post id.

@ProviderFor(watchOrganizerPostTexts)
final watchOrganizerPostTextsProvider = WatchOrganizerPostTextsFamily._();

/// The words of [organizerId]'s follower updates by post id.

final class WatchOrganizerPostTextsProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, String>>,
          Map<String, String>,
          Stream<Map<String, String>>
        >
    with
        $FutureModifier<Map<String, String>>,
        $StreamProvider<Map<String, String>> {
  /// The words of [organizerId]'s follower updates by post id.
  WatchOrganizerPostTextsProvider._({
    required WatchOrganizerPostTextsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'watchOrganizerPostTextsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$watchOrganizerPostTextsHash();

  @override
  String toString() {
    return r'watchOrganizerPostTextsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<Map<String, String>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<Map<String, String>> create(Ref ref) {
    final argument = this.argument as String;
    return watchOrganizerPostTexts(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WatchOrganizerPostTextsProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$watchOrganizerPostTextsHash() =>
    r'c79b52710b142067bd533b33ca9a55dd1b8f9a8e';

/// The words of [organizerId]'s follower updates by post id.

final class WatchOrganizerPostTextsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<Map<String, String>>, String> {
  WatchOrganizerPostTextsFamily._()
    : super(
        retry: null,
        name: r'watchOrganizerPostTextsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The words of [organizerId]'s follower updates by post id.

  WatchOrganizerPostTextsProvider call(String organizerId) =>
      WatchOrganizerPostTextsProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'watchOrganizerPostTextsProvider';
}
