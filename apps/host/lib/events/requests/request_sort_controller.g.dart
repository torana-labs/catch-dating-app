// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'request_sort_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Where this phone has just put people who asked to join one event, before
/// the guest list shows it. The team shares the piles, and nobody is told.

@ProviderFor(HostEventRequestSortController)
final hostEventRequestSortControllerProvider =
    HostEventRequestSortControllerFamily._();

/// Where this phone has just put people who asked to join one event, before
/// the guest list shows it. The team shares the piles, and nobody is told.
final class HostEventRequestSortControllerProvider
    extends
        $NotifierProvider<
          HostEventRequestSortController,
          Map<String, HostApplicationPile?>
        > {
  /// Where this phone has just put people who asked to join one event, before
  /// the guest list shows it. The team shares the piles, and nobody is told.
  HostEventRequestSortControllerProvider._({
    required HostEventRequestSortControllerFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostEventRequestSortControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostEventRequestSortControllerHash();

  @override
  String toString() {
    return r'hostEventRequestSortControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  HostEventRequestSortController create() => HostEventRequestSortController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, HostApplicationPile?> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, HostApplicationPile?>>(
        value,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostEventRequestSortControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostEventRequestSortControllerHash() =>
    r'836c3baf775eee98774d0e761f4297e349803ccc';

/// Where this phone has just put people who asked to join one event, before
/// the guest list shows it. The team shares the piles, and nobody is told.

final class HostEventRequestSortControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostEventRequestSortController,
          Map<String, HostApplicationPile?>,
          Map<String, HostApplicationPile?>,
          Map<String, HostApplicationPile?>,
          String
        > {
  HostEventRequestSortControllerFamily._()
    : super(
        retry: null,
        name: r'hostEventRequestSortControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Where this phone has just put people who asked to join one event, before
  /// the guest list shows it. The team shares the piles, and nobody is told.

  HostEventRequestSortControllerProvider call(String eventId) =>
      HostEventRequestSortControllerProvider._(argument: eventId, from: this);

  @override
  String toString() => r'hostEventRequestSortControllerProvider';
}

/// Where this phone has just put people who asked to join one event, before
/// the guest list shows it. The team shares the piles, and nobody is told.

abstract class _$HostEventRequestSortController
    extends $Notifier<Map<String, HostApplicationPile?>> {
  late final _$args = ref.$arg as String;
  String get eventId => _$args;

  Map<String, HostApplicationPile?> build(String eventId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              Map<String, HostApplicationPile?>,
              Map<String, HostApplicationPile?>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                Map<String, HostApplicationPile?>,
                Map<String, HostApplicationPile?>
              >,
              Map<String, HostApplicationPile?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
