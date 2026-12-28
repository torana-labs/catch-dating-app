// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rehearsal_late_join_sheet.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Opens the late joiner sheet for one made-up guest, over practice tools.
///
/// The sheet reads the host's rehearsal assistance review
/// ([eventRehearsalAssistanceProvider]) and the chosen group's movement
/// review ([eventRehearsalMovementProvider]). It writes through the
/// assistance editor ([EventRehearsalAssistanceEditor]), which sends
/// `controlEventRehearsal` assistance commands: `publish` (Publish
/// directions), `configureAutomation` (Save update settings),
/// `pauseAutomation`, `resumeAutomation`, `dispatch` (Send in practice)
/// and `receipt` (a later report for one attempt). The editor keeps one
/// unresolved command per rehearsal and retries it unchanged.

@ProviderFor(hostRehearsalLateJoinActions)
final hostRehearsalLateJoinActionsProvider =
    HostRehearsalLateJoinActionsProvider._();

/// Opens the late joiner sheet for one made-up guest, over practice tools.
///
/// The sheet reads the host's rehearsal assistance review
/// ([eventRehearsalAssistanceProvider]) and the chosen group's movement
/// review ([eventRehearsalMovementProvider]). It writes through the
/// assistance editor ([EventRehearsalAssistanceEditor]), which sends
/// `controlEventRehearsal` assistance commands: `publish` (Publish
/// directions), `configureAutomation` (Save update settings),
/// `pauseAutomation`, `resumeAutomation`, `dispatch` (Send in practice)
/// and `receipt` (a later report for one attempt). The editor keeps one
/// unresolved command per rehearsal and retries it unchanged.

final class HostRehearsalLateJoinActionsProvider
    extends
        $FunctionalProvider<
          HostRehearsalLateJoinActions,
          HostRehearsalLateJoinActions,
          HostRehearsalLateJoinActions
        >
    with $Provider<HostRehearsalLateJoinActions> {
  /// Opens the late joiner sheet for one made-up guest, over practice tools.
  ///
  /// The sheet reads the host's rehearsal assistance review
  /// ([eventRehearsalAssistanceProvider]) and the chosen group's movement
  /// review ([eventRehearsalMovementProvider]). It writes through the
  /// assistance editor ([EventRehearsalAssistanceEditor]), which sends
  /// `controlEventRehearsal` assistance commands: `publish` (Publish
  /// directions), `configureAutomation` (Save update settings),
  /// `pauseAutomation`, `resumeAutomation`, `dispatch` (Send in practice)
  /// and `receipt` (a later report for one attempt). The editor keeps one
  /// unresolved command per rehearsal and retries it unchanged.
  HostRehearsalLateJoinActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostRehearsalLateJoinActionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostRehearsalLateJoinActionsHash();

  @$internal
  @override
  $ProviderElement<HostRehearsalLateJoinActions> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostRehearsalLateJoinActions create(Ref ref) {
    return hostRehearsalLateJoinActions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostRehearsalLateJoinActions value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostRehearsalLateJoinActions>(value),
    );
  }
}

String _$hostRehearsalLateJoinActionsHash() =>
    r'98e32693026ce7886fc4bff28051f60a3cf92ff6';
