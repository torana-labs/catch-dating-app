// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_photos_ready_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the host can tell guests the photos are ready, when they did, and
/// telling them. The server tells each guest once, so pressing it twice is
/// safe.

@ProviderFor(HostPhotosReadyController)
final hostPhotosReadyControllerProvider = HostPhotosReadyControllerFamily._();

/// Whether the host can tell guests the photos are ready, when they did, and
/// telling them. The server tells each guest once, so pressing it twice is
/// safe.
final class HostPhotosReadyControllerProvider
    extends
        $AsyncNotifierProvider<
          HostPhotosReadyController,
          EventPhotosReadyNotice
        > {
  /// Whether the host can tell guests the photos are ready, when they did, and
  /// telling them. The server tells each guest once, so pressing it twice is
  /// safe.
  HostPhotosReadyControllerProvider._({
    required HostPhotosReadyControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostPhotosReadyControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostPhotosReadyControllerHash();

  @override
  String toString() {
    return r'hostPhotosReadyControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  HostPhotosReadyController create() => HostPhotosReadyController();

  @override
  bool operator ==(Object other) {
    return other is HostPhotosReadyControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostPhotosReadyControllerHash() =>
    r'f18bed4460a61e49fdbd70792cfac77cd534d08d';

/// Whether the host can tell guests the photos are ready, when they did, and
/// telling them. The server tells each guest once, so pressing it twice is
/// safe.

final class HostPhotosReadyControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostPhotosReadyController,
          AsyncValue<EventPhotosReadyNotice>,
          EventPhotosReadyNotice,
          FutureOr<EventPhotosReadyNotice>,
          String
        > {
  HostPhotosReadyControllerFamily._()
    : super(
        retry: null,
        name: r'hostPhotosReadyControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether the host can tell guests the photos are ready, when they did, and
  /// telling them. The server tells each guest once, so pressing it twice is
  /// safe.

  HostPhotosReadyControllerProvider call(String eventId) =>
      HostPhotosReadyControllerProvider._(argument: eventId, from: this);

  @override
  String toString() => r'hostPhotosReadyControllerProvider';
}

/// Whether the host can tell guests the photos are ready, when they did, and
/// telling them. The server tells each guest once, so pressing it twice is
/// safe.

abstract class _$HostPhotosReadyController
    extends $AsyncNotifier<EventPhotosReadyNotice> {
  late final _$args = ref.$arg as String;
  String get eventId => _$args;

  FutureOr<EventPhotosReadyNotice> build(String eventId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<EventPhotosReadyNotice>, EventPhotosReadyNotice>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<EventPhotosReadyNotice>,
                EventPhotosReadyNotice
              >,
              AsyncValue<EventPhotosReadyNotice>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
