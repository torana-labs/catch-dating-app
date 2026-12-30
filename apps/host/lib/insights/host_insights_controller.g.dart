// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_insights_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The organizer's report for one period through the cached host-reports
/// read ([hostAnalyticsProvider], tagged `hostReports`): the stats, bookings
/// per day or week, where visitors came from and the fullest nights.

@ProviderFor(hostInsightsController)
final hostInsightsControllerProvider = HostInsightsControllerFamily._();

/// The organizer's report for one period through the cached host-reports
/// read ([hostAnalyticsProvider], tagged `hostReports`): the stats, bookings
/// per day or week, where visitors came from and the fullest nights.

final class HostInsightsControllerProvider
    extends
        $FunctionalProvider<
          HostInsightsState,
          HostInsightsState,
          HostInsightsState
        >
    with $Provider<HostInsightsState> {
  /// The organizer's report for one period through the cached host-reports
  /// read ([hostAnalyticsProvider], tagged `hostReports`): the stats, bookings
  /// per day or week, where visitors came from and the fullest nights.
  HostInsightsControllerProvider._({
    required HostInsightsControllerFamily super.from,
    required HostInsightsRequest super.argument,
  }) : super(
         retry: null,
         name: r'hostInsightsControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostInsightsControllerHash();

  @override
  String toString() {
    return r'hostInsightsControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostInsightsState> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostInsightsState create(Ref ref) {
    final argument = this.argument as HostInsightsRequest;
    return hostInsightsController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostInsightsState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostInsightsState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostInsightsControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostInsightsControllerHash() =>
    r'8fbd29898a6ff6e75ac288788dfb77b5475636a0';

/// The organizer's report for one period through the cached host-reports
/// read ([hostAnalyticsProvider], tagged `hostReports`): the stats, bookings
/// per day or week, where visitors came from and the fullest nights.

final class HostInsightsControllerFamily extends $Family
    with $FunctionalFamilyOverride<HostInsightsState, HostInsightsRequest> {
  HostInsightsControllerFamily._()
    : super(
        retry: null,
        name: r'hostInsightsControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The organizer's report for one period through the cached host-reports
  /// read ([hostAnalyticsProvider], tagged `hostReports`): the stats, bookings
  /// per day or week, where visitors came from and the fullest nights.

  HostInsightsControllerProvider call(HostInsightsRequest request) =>
      HostInsightsControllerProvider._(argument: request, from: this);

  @override
  String toString() => r'hostInsightsControllerProvider';
}

/// The all-time numbers under the report; null until the organizer is read.
/// Followers and the rating come with the organizer, the hosted events are
/// counted once, and the guests who came back are read only for someone who
/// may see the guests.

@ProviderFor(hostInsightsAllTime)
final hostInsightsAllTimeProvider = HostInsightsAllTimeFamily._();

/// The all-time numbers under the report; null until the organizer is read.
/// Followers and the rating come with the organizer, the hosted events are
/// counted once, and the guests who came back are read only for someone who
/// may see the guests.

final class HostInsightsAllTimeProvider
    extends
        $FunctionalProvider<
          HostInsightsAllTime?,
          HostInsightsAllTime?,
          HostInsightsAllTime?
        >
    with $Provider<HostInsightsAllTime?> {
  /// The all-time numbers under the report; null until the organizer is read.
  /// Followers and the rating come with the organizer, the hosted events are
  /// counted once, and the guests who came back are read only for someone who
  /// may see the guests.
  HostInsightsAllTimeProvider._({
    required HostInsightsAllTimeFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'hostInsightsAllTimeProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostInsightsAllTimeHash();

  @override
  String toString() {
    return r'hostInsightsAllTimeProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostInsightsAllTime?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostInsightsAllTime? create(Ref ref) {
    final argument = this.argument as String;
    return hostInsightsAllTime(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostInsightsAllTime? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostInsightsAllTime?>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostInsightsAllTimeProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostInsightsAllTimeHash() =>
    r'26d36a1e83b0b66bda19fbd2cce0949730940ec6';

/// The all-time numbers under the report; null until the organizer is read.
/// Followers and the rating come with the organizer, the hosted events are
/// counted once, and the guests who came back are read only for someone who
/// may see the guests.

final class HostInsightsAllTimeFamily extends $Family
    with $FunctionalFamilyOverride<HostInsightsAllTime?, String> {
  HostInsightsAllTimeFamily._()
    : super(
        retry: null,
        name: r'hostInsightsAllTimeProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The all-time numbers under the report; null until the organizer is read.
  /// Followers and the rating come with the organizer, the hosted events are
  /// counted once, and the guests who came back are read only for someone who
  /// may see the guests.

  HostInsightsAllTimeProvider call(String organizerId) =>
      HostInsightsAllTimeProvider._(argument: organizerId, from: this);

  @override
  String toString() => r'hostInsightsAllTimeProvider';
}

/// The commands Insights and the event report run on their reads.

@ProviderFor(hostInsightsActions)
final hostInsightsActionsProvider = HostInsightsActionsProvider._();

/// The commands Insights and the event report run on their reads.

final class HostInsightsActionsProvider
    extends
        $FunctionalProvider<
          HostInsightsActions,
          HostInsightsActions,
          HostInsightsActions
        >
    with $Provider<HostInsightsActions> {
  /// The commands Insights and the event report run on their reads.
  HostInsightsActionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hostInsightsActionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hostInsightsActionsHash();

  @$internal
  @override
  $ProviderElement<HostInsightsActions> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostInsightsActions create(Ref ref) {
    return hostInsightsActions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostInsightsActions value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostInsightsActions>(value),
    );
  }
}

String _$hostInsightsActionsHash() =>
    r'c54d5782360f325f8d3611069749a2a0f097bb3c';

/// The report for one past event, composed from its read owners: the
/// participation roster (who booked and came), the roster view (new faces),
/// the attendees (the faces), the reviews, the organizer's coming events,
/// and the event's row in the cached host report (ticket sales, payments and
/// pairs who matched) with its coach block, analysed by `EventSuccessCoach`
/// with the event's playbook. A pending report leaves those figures out; a
/// failed one says so beside a retry, and so do failed reviews.

@ProviderFor(hostEventReportController)
final hostEventReportControllerProvider = HostEventReportControllerFamily._();

/// The report for one past event, composed from its read owners: the
/// participation roster (who booked and came), the roster view (new faces),
/// the attendees (the faces), the reviews, the organizer's coming events,
/// and the event's row in the cached host report (ticket sales, payments and
/// pairs who matched) with its coach block, analysed by `EventSuccessCoach`
/// with the event's playbook. A pending report leaves those figures out; a
/// failed one says so beside a retry, and so do failed reviews.

final class HostEventReportControllerProvider
    extends
        $FunctionalProvider<
          HostEventReportState,
          HostEventReportState,
          HostEventReportState
        >
    with $Provider<HostEventReportState> {
  /// The report for one past event, composed from its read owners: the
  /// participation roster (who booked and came), the roster view (new faces),
  /// the attendees (the faces), the reviews, the organizer's coming events,
  /// and the event's row in the cached host report (ticket sales, payments and
  /// pairs who matched) with its coach block, analysed by `EventSuccessCoach`
  /// with the event's playbook. A pending report leaves those figures out; a
  /// failed one says so beside a retry, and so do failed reviews.
  HostEventReportControllerProvider._({
    required HostEventReportControllerFamily super.from,
    required HostEventReportRequest super.argument,
  }) : super(
         retry: null,
         name: r'hostEventReportControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$hostEventReportControllerHash();

  @override
  String toString() {
    return r'hostEventReportControllerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<HostEventReportState> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HostEventReportState create(Ref ref) {
    final argument = this.argument as HostEventReportRequest;
    return hostEventReportController(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HostEventReportState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HostEventReportState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HostEventReportControllerProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$hostEventReportControllerHash() =>
    r'8ae0c9b04f95b1d38c53d8fb96416f108b1f4ee2';

/// The report for one past event, composed from its read owners: the
/// participation roster (who booked and came), the roster view (new faces),
/// the attendees (the faces), the reviews, the organizer's coming events,
/// and the event's row in the cached host report (ticket sales, payments and
/// pairs who matched) with its coach block, analysed by `EventSuccessCoach`
/// with the event's playbook. A pending report leaves those figures out; a
/// failed one says so beside a retry, and so do failed reviews.

final class HostEventReportControllerFamily extends $Family
    with
        $FunctionalFamilyOverride<
          HostEventReportState,
          HostEventReportRequest
        > {
  HostEventReportControllerFamily._()
    : super(
        retry: null,
        name: r'hostEventReportControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The report for one past event, composed from its read owners: the
  /// participation roster (who booked and came), the roster view (new faces),
  /// the attendees (the faces), the reviews, the organizer's coming events,
  /// and the event's row in the cached host report (ticket sales, payments and
  /// pairs who matched) with its coach block, analysed by `EventSuccessCoach`
  /// with the event's playbook. A pending report leaves those figures out; a
  /// failed one says so beside a retry, and so do failed reviews.

  HostEventReportControllerProvider call(HostEventReportRequest request) =>
      HostEventReportControllerProvider._(argument: request, from: this);

  @override
  String toString() => r'hostEventReportControllerProvider';
}
