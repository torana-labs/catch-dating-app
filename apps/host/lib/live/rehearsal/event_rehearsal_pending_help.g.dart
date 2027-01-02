// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_rehearsal_pending_help.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Practice help requests whose decision has no confirmed answer yet.

@ProviderFor(EventRehearsalPendingHelp)
final eventRehearsalPendingHelpProvider = EventRehearsalPendingHelpProvider._();

/// Practice help requests whose decision has no confirmed answer yet.
final class EventRehearsalPendingHelpProvider
    extends
        $NotifierProvider<EventRehearsalPendingHelp, Set<RehearsalHelpScope>> {
  /// Practice help requests whose decision has no confirmed answer yet.
  EventRehearsalPendingHelpProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventRehearsalPendingHelpProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventRehearsalPendingHelpHash();

  @$internal
  @override
  EventRehearsalPendingHelp create() => EventRehearsalPendingHelp();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<RehearsalHelpScope> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<RehearsalHelpScope>>(value),
    );
  }
}

String _$eventRehearsalPendingHelpHash() =>
    r'1b1de039f325dccbd61ceddc5698d0b541de5af7';

/// Practice help requests whose decision has no confirmed answer yet.

abstract class _$EventRehearsalPendingHelp
    extends $Notifier<Set<RehearsalHelpScope>> {
  Set<RehearsalHelpScope> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<Set<RehearsalHelpScope>, Set<RehearsalHelpScope>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Set<RehearsalHelpScope>, Set<RehearsalHelpScope>>,
              Set<RehearsalHelpScope>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
