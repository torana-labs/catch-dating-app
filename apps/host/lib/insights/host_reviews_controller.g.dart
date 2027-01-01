// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_reviews_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The organizer's newest reviews under the events they are about.

@ProviderFor(hostReviewsController)
final hostReviewsControllerProvider = HostReviewsControllerFamily._();

/// The organizer's newest reviews under the events they are about.

final class HostReviewsControllerProvider
    extends
        $FunctionalProvider<
          HostReviewsState,
          HostReviewsState,
          HostReviewsState
        >
    with $Provider<HostReviewsState> {
  /// The organizer's newest reviews under the events they are about.
  HostReviewsControllerProvider._({
    required HostReviewsControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostReviewsControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostReviewsControllerHash();

  @override
  String toString() {
    return r'hostReviewsControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostReviewsState> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  HostReviewsState create(Ref ref) {
    final argument = this.argument as String;
    return hostReviewsController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostReviewsState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostReviewsState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostReviewsControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostReviewsControllerHash() =>
    r'26cd048ab27166ad646ccc5c7093bda5847d9e32';

/// The organizer's newest reviews under the events they are about.

final class HostReviewsControllerFamily extends $Family
    with $FunctionalFamilyOverride<HostReviewsState, String> {
  HostReviewsControllerFamily._()
    : super(
        retry: null,
        name: r'hostReviewsControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The organizer's newest reviews under the events they are about.

  HostReviewsControllerProvider call(String organizerId) =>
      HostReviewsControllerProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'hostReviewsControllerProvider';
}
