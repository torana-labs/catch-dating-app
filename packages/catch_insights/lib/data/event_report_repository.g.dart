// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_report_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(eventReportRepository)
final eventReportRepositoryProvider = EventReportRepositoryProvider._();

final class EventReportRepositoryProvider
    extends
        $FunctionalProvider<
          EventReportRepository,
          EventReportRepository,
          EventReportRepository
        >
    with $Provider<EventReportRepository> {
  EventReportRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eventReportRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eventReportRepositoryHash();

  @$internal
  @override
  $ProviderElement<EventReportRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EventReportRepository create(Ref ref) {
    return eventReportRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EventReportRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EventReportRepository>(value),
    );
  }
}

String _$eventReportRepositoryHash() =>
    r'65f7975be27923864ae8728aa3191e700051bc03';
