// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'events_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The organizer's programs for the Events tab, live from
/// `organizerProgramViews` with their counts (#2306), archived ones left
/// out; null until they are read, so a failed read never says there are none
/// and never fails Events.

@ProviderFor(hostEventsPrograms)
final hostEventsProgramsProvider = HostEventsProgramsFamily._();

/// The organizer's programs for the Events tab, live from
/// `organizerProgramViews` with their counts (#2306), archived ones left
/// out; null until they are read, so a failed read never says there are none
/// and never fails Events.

final class HostEventsProgramsProvider
    extends
        $FunctionalProvider<
          List<OrganizerProgramListRow>?,
          List<OrganizerProgramListRow>?,
          List<OrganizerProgramListRow>?
        >
    with $Provider<List<OrganizerProgramListRow>?> {
  /// The organizer's programs for the Events tab, live from
  /// `organizerProgramViews` with their counts (#2306), archived ones left
  /// out; null until they are read, so a failed read never says there are none
  /// and never fails Events.
  HostEventsProgramsProvider._({
    required HostEventsProgramsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostEventsProgramsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostEventsProgramsHash();

  @override
  String toString() {
    return r'hostEventsProgramsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<List<OrganizerProgramListRow>?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<OrganizerProgramListRow>? create(Ref ref) {
    final argument = this.argument as String;
    return hostEventsPrograms(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<OrganizerProgramListRow>? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<OrganizerProgramListRow>?>(
        value,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostEventsProgramsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostEventsProgramsHash() =>
    r'ae22305c35110202aa67e411841b57458ba318a5';

/// The organizer's programs for the Events tab, live from
/// `organizerProgramViews` with their counts (#2306), archived ones left
/// out; null until they are read, so a failed read never says there are none
/// and never fails Events.

final class HostEventsProgramsFamily extends $Family
    with $FunctionalFamilyOverride<List<OrganizerProgramListRow>?, String> {
  HostEventsProgramsFamily._()
    : super(
        retry: null,
        name: r'hostEventsProgramsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The organizer's programs for the Events tab, live from
  /// `organizerProgramViews` with their counts (#2306), archived ones left
  /// out; null until they are read, so a failed read never says there are none
  /// and never fails Events.

  HostEventsProgramsProvider call(String organizerId) =>
      HostEventsProgramsProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'hostEventsProgramsProvider';
}

/// The Events tab: the coming events and the drafts through their
/// listeners, past events through the events read owner, and the
/// programs. The listeners keep Upcoming and the drafts current; the
/// screen calls [refreshHostEventsHistory] when Create or a workspace
/// returns, so an event published or cancelled there moves to Past.

@ProviderFor(hostEventsController)
final hostEventsControllerProvider = HostEventsControllerFamily._();

/// The Events tab: the coming events and the drafts through their
/// listeners, past events through the events read owner, and the
/// programs. The listeners keep Upcoming and the drafts current; the
/// screen calls [refreshHostEventsHistory] when Create or a workspace
/// returns, so an event published or cancelled there moves to Past.

final class HostEventsControllerProvider
    extends
        $FunctionalProvider<HostEventsState, HostEventsState, HostEventsState>
    with $Provider<HostEventsState> {
  /// The Events tab: the coming events and the drafts through their
  /// listeners, past events through the events read owner, and the
  /// programs. The listeners keep Upcoming and the drafts current; the
  /// screen calls [refreshHostEventsHistory] when Create or a workspace
  /// returns, so an event published or cancelled there moves to Past.
  HostEventsControllerProvider._({
    required HostEventsControllerFamily super.from,
    required HostEventsRequest super.argument,
  }) : super(
         retry: null,
         name: r'hostEventsControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostEventsControllerHash();

  @override
  String toString() {
    return r'hostEventsControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostEventsState> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  HostEventsState create(Ref ref) {
    final argument = this.argument as HostEventsRequest;
    return hostEventsController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostEventsState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostEventsState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostEventsControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostEventsControllerHash() =>
    r'3712fb1c75d088ba54a5c9dd200cda4977f78360';

/// The Events tab: the coming events and the drafts through their
/// listeners, past events through the events read owner, and the
/// programs. The listeners keep Upcoming and the drafts current; the
/// screen calls [refreshHostEventsHistory] when Create or a workspace
/// returns, so an event published or cancelled there moves to Past.

final class HostEventsControllerFamily extends $Family
    with $FunctionalFamilyOverride<HostEventsState, HostEventsRequest> {
  HostEventsControllerFamily._()
    : super(
        retry: null,
        name: r'hostEventsControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The Events tab: the coming events and the drafts through their
  /// listeners, past events through the events read owner, and the
  /// programs. The listeners keep Upcoming and the drafts current; the
  /// screen calls [refreshHostEventsHistory] when Create or a workspace
  /// returns, so an event published or cancelled there moves to Past.

  HostEventsControllerProvider call(HostEventsRequest request) =>
      HostEventsControllerProvider._(argument: request, from: this);

  @override
  String toString() => r'hostEventsControllerProvider';
}

/// The commands that start this screen's reads again or read further.

@ProviderFor(hostEventsReadActions)
final hostEventsReadActionsProvider = HostEventsReadActionsProvider._();

/// The commands that start this screen's reads again or read further.

final class HostEventsReadActionsProvider
    extends
        $FunctionalProvider<
          HostEventsReadActions,
          HostEventsReadActions,
          HostEventsReadActions
        >
    with $Provider<HostEventsReadActions> {
  /// The commands that start this screen's reads again or read further.
  HostEventsReadActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostEventsReadActionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostEventsReadActionsHash();

  @$internal
  @override
  $ProviderElement<HostEventsReadActions> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostEventsReadActions create(Ref ref) {
    return hostEventsReadActions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostEventsReadActions value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostEventsReadActions>(value),
    );
  }
}

String _$hostEventsReadActionsHash() =>
    r'1047f254283f597637c075dd8ae6808797439095';
