// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_assistance_pending_settings.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Groups whose late arrival setting has no confirmed answer yet.

@ProviderFor(EventAssistancePendingSettings)
final eventAssistancePendingSettingsProvider =
    EventAssistancePendingSettingsProvider._();

/// Groups whose late arrival setting has no confirmed answer yet.
final class EventAssistancePendingSettingsProvider
    extends
        $NotifierProvider<
          EventAssistancePendingSettings,
          Set<EventAssistanceGroupScope>
        > {
  /// Groups whose late arrival setting has no confirmed answer yet.
  EventAssistancePendingSettingsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventAssistancePendingSettingsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventAssistancePendingSettingsHash();

  @$internal
  @override
  EventAssistancePendingSettings create() => EventAssistancePendingSettings();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<EventAssistanceGroupScope> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<EventAssistanceGroupScope>>(
        value,
      ),
    );
  }
}

String _$eventAssistancePendingSettingsHash() =>
    r'27e49225c29a86348b1d98a4ea5a1d7d6cf7d77c';

/// Groups whose late arrival setting has no confirmed answer yet.

abstract class _$EventAssistancePendingSettings
    extends $Notifier<Set<EventAssistanceGroupScope>> {
  Set<EventAssistanceGroupScope> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              Set<EventAssistanceGroupScope>,
              Set<EventAssistanceGroupScope>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                Set<EventAssistanceGroupScope>,
                Set<EventAssistanceGroupScope>
              >,
              Set<EventAssistanceGroupScope>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
