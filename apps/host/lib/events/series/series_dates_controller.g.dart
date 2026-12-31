// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'series_dates_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Publishes the drafts of one weekly series. It keeps itself alive until
/// every date has a result, whether or not the sheet is still open.

@ProviderFor(HostSeriesDatesController)
final hostSeriesDatesControllerProvider = HostSeriesDatesControllerFamily._();

/// Publishes the drafts of one weekly series. It keeps itself alive until
/// every date has a result, whether or not the sheet is still open.
final class HostSeriesDatesControllerProvider
    extends $NotifierProvider<HostSeriesDatesController, HostSeriesDatesState> {
  /// Publishes the drafts of one weekly series. It keeps itself alive until
  /// every date has a result, whether or not the sheet is still open.
  HostSeriesDatesControllerProvider._({
    required HostSeriesDatesControllerFamily super.from,
    required ({String organizerId, String seriesId}) super.argument,
  }) : super(
         retry: null,
         name: r'hostSeriesDatesControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostSeriesDatesControllerHash();

  @override
  String toString() {
    return r'hostSeriesDatesControllerProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  HostSeriesDatesController create() => HostSeriesDatesController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostSeriesDatesState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostSeriesDatesState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostSeriesDatesControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostSeriesDatesControllerHash() =>
    r'080507ac38a200da5717aaca0b53a2ebf730a2e0';

/// Publishes the drafts of one weekly series. It keeps itself alive until
/// every date has a result, whether or not the sheet is still open.

final class HostSeriesDatesControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostSeriesDatesController,
          HostSeriesDatesState,
          HostSeriesDatesState,
          HostSeriesDatesState,
          ({String organizerId, String seriesId})
        > {
  HostSeriesDatesControllerFamily._()
    : super(
        retry: null,
        name: r'hostSeriesDatesControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Publishes the drafts of one weekly series. It keeps itself alive until
  /// every date has a result, whether or not the sheet is still open.

  HostSeriesDatesControllerProvider call({
    required String organizerId,
    required String seriesId,
  }) => HostSeriesDatesControllerProvider._(
    argument: (organizerId: organizerId, seriesId: seriesId),
    from: this,
  );

  @override
  String toString() => r'hostSeriesDatesControllerProvider';
}

/// Publishes the drafts of one weekly series. It keeps itself alive until
/// every date has a result, whether or not the sheet is still open.

abstract class _$HostSeriesDatesController
    extends $Notifier<HostSeriesDatesState> {
  late final _$args = ref.$arg as ({String organizerId, String seriesId});
  String get organizerId => _$args.organizerId;
  String get seriesId => _$args.seriesId;

  HostSeriesDatesState build({
    required String organizerId,
    required String seriesId,
  });
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<HostSeriesDatesState, HostSeriesDatesState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<HostSeriesDatesState, HostSeriesDatesState>,
              HostSeriesDatesState,
              Object?,
              Object?
            >;
    return element.handleCreate(
      ref,
      () => build(organizerId: _$args.organizerId, seriesId: _$args.seriesId),
    );
  }
}
