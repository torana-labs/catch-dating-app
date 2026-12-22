// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'organizer_detail_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// **Pattern D: View-model provider**
///
/// Combines the organizer's page record with what depends on the reader: who
/// they are, whether they follow, and whether they run it.
///
/// A guest reads the published page. The Host app opens the same screen as a
/// preview and reads the page as publishing now would build it, so a draft
/// shows there before anyone else can see it.
// provider-graph: high-fan-out:organizerDetailViewModelProvider accepted -- One organizer page read: the page record, the organizer behind it, the viewer's identity, profile and follow, and the screen clock that decides which events are still to come, so a capture or test can fix the time.

@ProviderFor(organizerDetailViewModel)
final organizerDetailViewModelProvider = OrganizerDetailViewModelFamily._();

/// **Pattern D: View-model provider**
///
/// Combines the organizer's page record with what depends on the reader: who
/// they are, whether they follow, and whether they run it.
///
/// A guest reads the published page. The Host app opens the same screen as a
/// preview and reads the page as publishing now would build it, so a draft
/// shows there before anyone else can see it.
// provider-graph: high-fan-out:organizerDetailViewModelProvider accepted -- One organizer page read: the page record, the organizer behind it, the viewer's identity, profile and follow, and the screen clock that decides which events are still to come, so a capture or test can fix the time.

final class OrganizerDetailViewModelProvider
    extends
        $FunctionalProvider<
          AsyncValue<OrganizerDetailViewModel?>,
          AsyncValue<OrganizerDetailViewModel?>,
          AsyncValue<OrganizerDetailViewModel?>
        >
    with $Provider<AsyncValue<OrganizerDetailViewModel?>> {
  /// **Pattern D: View-model provider**
  ///
  /// Combines the organizer's page record with what depends on the reader: who
  /// they are, whether they follow, and whether they run it.
  ///
  /// A guest reads the published page. The Host app opens the same screen as a
  /// preview and reads the page as publishing now would build it, so a draft
  /// shows there before anyone else can see it.
  // provider-graph: high-fan-out:organizerDetailViewModelProvider accepted -- One organizer page read: the page record, the organizer behind it, the viewer's identity, profile and follow, and the screen clock that decides which events are still to come, so a capture or test can fix the time.
  OrganizerDetailViewModelProvider._({
    required OrganizerDetailViewModelFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'organizerDetailViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$organizerDetailViewModelHash();

  @override
  String toString() {
    return r'organizerDetailViewModelProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<AsyncValue<OrganizerDetailViewModel?>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<OrganizerDetailViewModel?> create(Ref ref) {
    final argument = this.argument as String;
    return organizerDetailViewModel(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<OrganizerDetailViewModel?> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<AsyncValue<OrganizerDetailViewModel?>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is OrganizerDetailViewModelProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$organizerDetailViewModelHash() =>
    r'cf94c5c8669287eefcfe7dca194c21649ed8e3ca';

/// **Pattern D: View-model provider**
///
/// Combines the organizer's page record with what depends on the reader: who
/// they are, whether they follow, and whether they run it.
///
/// A guest reads the published page. The Host app opens the same screen as a
/// preview and reads the page as publishing now would build it, so a draft
/// shows there before anyone else can see it.
// provider-graph: high-fan-out:organizerDetailViewModelProvider accepted -- One organizer page read: the page record, the organizer behind it, the viewer's identity, profile and follow, and the screen clock that decides which events are still to come, so a capture or test can fix the time.

final class OrganizerDetailViewModelFamily extends $Family
    with
        $FunctionalFamilyOverride<
          AsyncValue<OrganizerDetailViewModel?>,
          String
        > {
  OrganizerDetailViewModelFamily._()
    : super(
        retry: null,
        name: r'organizerDetailViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// **Pattern D: View-model provider**
  ///
  /// Combines the organizer's page record with what depends on the reader: who
  /// they are, whether they follow, and whether they run it.
  ///
  /// A guest reads the published page. The Host app opens the same screen as a
  /// preview and reads the page as publishing now would build it, so a draft
  /// shows there before anyone else can see it.
  // provider-graph: high-fan-out:organizerDetailViewModelProvider accepted -- One organizer page read: the page record, the organizer behind it, the viewer's identity, profile and follow, and the screen clock that decides which events are still to come, so a capture or test can fix the time.

  OrganizerDetailViewModelProvider call(String organizerId) =>
      OrganizerDetailViewModelProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'organizerDetailViewModelProvider';
}
