// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'application_sort_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Everyone on [request]'s form whom nobody has answered yet, in the piles
/// the organizer's team shares. The list is live, so a teammate's move shows
/// here too. A move changes only the pile: nobody is told.

@ProviderFor(HostApplicationSortController)
final hostApplicationSortControllerProvider =
    HostApplicationSortControllerFamily._();

/// Everyone on [request]'s form whom nobody has answered yet, in the piles
/// the organizer's team shares. The list is live, so a teammate's move shows
/// here too. A move changes only the pile: nobody is told.
final class HostApplicationSortControllerProvider
    extends
        $NotifierProvider<
          HostApplicationSortController,
          HostApplicationSortState
        > {
  /// Everyone on [request]'s form whom nobody has answered yet, in the piles
  /// the organizer's team shares. The list is live, so a teammate's move shows
  /// here too. A move changes only the pile: nobody is told.
  HostApplicationSortControllerProvider._({
    required HostApplicationSortControllerFamily super.from,
    required HostFormResponseListRequest super.argument,
  }) : super(
         retry: null,
         name: r'hostApplicationSortControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostApplicationSortControllerHash();

  @override
  String toString() {
    return r'hostApplicationSortControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  HostApplicationSortController create() => HostApplicationSortController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostApplicationSortState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostApplicationSortState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostApplicationSortControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostApplicationSortControllerHash() =>
    r'0789c75ad7d195eb194d2ae15fdae7ba61be7c13';

/// Everyone on [request]'s form whom nobody has answered yet, in the piles
/// the organizer's team shares. The list is live, so a teammate's move shows
/// here too. A move changes only the pile: nobody is told.

final class HostApplicationSortControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HostApplicationSortController,
          HostApplicationSortState,
          HostApplicationSortState,
          HostApplicationSortState,
          HostFormResponseListRequest
        > {
  HostApplicationSortControllerFamily._()
    : super(
        retry: null,
        name: r'hostApplicationSortControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Everyone on [request]'s form whom nobody has answered yet, in the piles
  /// the organizer's team shares. The list is live, so a teammate's move shows
  /// here too. A move changes only the pile: nobody is told.

  HostApplicationSortControllerProvider call(
    HostFormResponseListRequest request,
  ) => HostApplicationSortControllerProvider._(argument: request, from: this);

  @override
  String toString() => r'hostApplicationSortControllerProvider';
}

/// Everyone on [request]'s form whom nobody has answered yet, in the piles
/// the organizer's team shares. The list is live, so a teammate's move shows
/// here too. A move changes only the pile: nobody is told.

abstract class _$HostApplicationSortController
    extends $Notifier<HostApplicationSortState> {
  late final _$args = ref.$arg as HostFormResponseListRequest;
  HostFormResponseListRequest get request => _$args;

  HostApplicationSortState build(HostFormResponseListRequest request);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<HostApplicationSortState, HostApplicationSortState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<HostApplicationSortState, HostApplicationSortState>,
              HostApplicationSortState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
