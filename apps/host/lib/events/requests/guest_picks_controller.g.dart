// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'guest_picks_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The Guests view's choices, which its dock under the page reads too.

@ProviderFor(HostEventGuestPicksController)
final hostEventGuestPicksControllerProvider =
    HostEventGuestPicksControllerFamily._();

/// The Guests view's choices, which its dock under the page reads too.
final class HostEventGuestPicksControllerProvider
    extends
        $NotifierProvider<HostEventGuestPicksController, HostEventGuestPicks> {
  /// The Guests view's choices, which its dock under the page reads too.
  HostEventGuestPicksControllerProvider._({
    required HostEventGuestPicksControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostEventGuestPicksControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostEventGuestPicksControllerHash();

  @override
  String toString() {
    return r'hostEventGuestPicksControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  HostEventGuestPicksController create() => HostEventGuestPicksController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostEventGuestPicks value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostEventGuestPicks>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostEventGuestPicksControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostEventGuestPicksControllerHash() =>
    r'c608f77c044e2b6b7b220eb4320f1edd080cfb0f';

/// The Guests view's choices, which its dock under the page reads too.

final class HostEventGuestPicksControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostEventGuestPicksController,
          HostEventGuestPicks,
          HostEventGuestPicks,
          HostEventGuestPicks,
          String
        > {
  HostEventGuestPicksControllerFamily._()
    : super(
        retry: null,
        name: r'hostEventGuestPicksControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The Guests view's choices, which its dock under the page reads too.

  HostEventGuestPicksControllerProvider call(String eventId) =>
      HostEventGuestPicksControllerProvider._(argument: eventId, from: this);

  @override
  String toString() => r'hostEventGuestPicksControllerProvider';
}

/// The Guests view's choices, which its dock under the page reads too.

abstract class _$HostEventGuestPicksController
    extends $Notifier<HostEventGuestPicks> {
  late final _$args = ref.$arg as String;
  String get eventId => _$args;

  HostEventGuestPicks build(String eventId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<HostEventGuestPicks, HostEventGuestPicks>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<HostEventGuestPicks, HostEventGuestPicks>,
              HostEventGuestPicks,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
