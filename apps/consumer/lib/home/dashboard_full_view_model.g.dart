// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dashboard_full_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Deprecated alias of `appClockProvider`; 1.3b moves the callers and deletes
/// it. Not annotated `@Deprecated`, which would flag Widgetbook's callers.

@ProviderFor(dashboardNow)
final dashboardNowProvider = DashboardNowProvider._();

/// Deprecated alias of `appClockProvider`; 1.3b moves the callers and deletes
/// it. Not annotated `@Deprecated`, which would flag Widgetbook's callers.

final class DashboardNowProvider
    extends $FunctionalProvider<DateTime, DateTime, DateTime>
    with $Provider<DateTime> {
  /// Deprecated alias of `appClockProvider`; 1.3b moves the callers and deletes
  /// it. Not annotated `@Deprecated`, which would flag Widgetbook's callers.
  DashboardNowProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dashboardNowProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dashboardNowHash();

  @$internal
  @override
  $ProviderElement<DateTime> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DateTime create(Ref ref) {
    return dashboardNow(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime>(value),
    );
  }
}

String _$dashboardNowHash() => r'493043b093160e1d5eeea1c587a86355fdba7532';

/// Combines the guest's bookings, attended events and discovery reads into
/// the time-axis Home model.

@ProviderFor(dashboardFullViewModel)
final dashboardFullViewModelProvider = DashboardFullViewModelFamily._();

/// Combines the guest's bookings, attended events and discovery reads into
/// the time-axis Home model.

final class DashboardFullViewModelProvider
    extends
        $FunctionalProvider<
          DashboardFullViewModel,
          DashboardFullViewModel,
          DashboardFullViewModel
        >
    with $Provider<DashboardFullViewModel> {
  /// Combines the guest's bookings, attended events and discovery reads into
  /// the time-axis Home model.
  DashboardFullViewModelProvider._({
    required DashboardFullViewModelFamily super.from,
    required ({
      List<GuestEventCard> signedUpEvents,
      UserProfile user,
      String uid,
      List<String> followedOrganizerIds,
    })
    super.argument,
  }) : super(
         retry: null,
         name: r'dashboardFullViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$dashboardFullViewModelHash();

  @override
  String toString() {
    return r'dashboardFullViewModelProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<DashboardFullViewModel> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DashboardFullViewModel create(Ref ref) {
    final argument =
        this.argument
            as ({
              List<GuestEventCard> signedUpEvents,
              UserProfile user,
              String uid,
              List<String> followedOrganizerIds,
            });
    return dashboardFullViewModel(
      ref,
      signedUpEvents: argument.signedUpEvents,
      user: argument.user,
      uid: argument.uid,
      followedOrganizerIds: argument.followedOrganizerIds,
    );
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DashboardFullViewModel value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DashboardFullViewModel>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DashboardFullViewModelProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$dashboardFullViewModelHash() =>
    r'6217932d91b86be5128201cefff8f7f983609332';

/// Combines the guest's bookings, attended events and discovery reads into
/// the time-axis Home model.

final class DashboardFullViewModelFamily extends $Family
    with
        $FunctionalFamilyOverride<
          DashboardFullViewModel,
          ({
            List<GuestEventCard> signedUpEvents,
            UserProfile user,
            String uid,
            List<String> followedOrganizerIds,
          })
        > {
  DashboardFullViewModelFamily._()
    : super(
        retry: null,
        name: r'dashboardFullViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Combines the guest's bookings, attended events and discovery reads into
  /// the time-axis Home model.

  DashboardFullViewModelProvider call({
    required List<GuestEventCard> signedUpEvents,
    required UserProfile user,
    required String uid,
    required List<String> followedOrganizerIds,
  }) => DashboardFullViewModelProvider._(
    argument: (
      signedUpEvents: signedUpEvents,
      user: user,
      uid: uid,
      followedOrganizerIds: followedOrganizerIds,
    ),
    from: this,
  );

  @override
  String toString() => r'dashboardFullViewModelProvider';
}

/// Builds the route-level state for Dashboard Home.
///
/// The route widget only switches over this state and composes the body;
/// provider waves, retry targets, header copy, and empty/full selection live
/// here.

@ProviderFor(dashboardHomeScreenState)
final dashboardHomeScreenStateProvider = DashboardHomeScreenStateProvider._();

/// Builds the route-level state for Dashboard Home.
///
/// The route widget only switches over this state and composes the body;
/// provider waves, retry targets, header copy, and empty/full selection live
/// here.

final class DashboardHomeScreenStateProvider
    extends
        $FunctionalProvider<
          DashboardHomeScreenState,
          DashboardHomeScreenState,
          DashboardHomeScreenState
        >
    with $Provider<DashboardHomeScreenState> {
  /// Builds the route-level state for Dashboard Home.
  ///
  /// The route widget only switches over this state and composes the body;
  /// provider waves, retry targets, header copy, and empty/full selection live
  /// here.
  DashboardHomeScreenStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dashboardHomeScreenStateProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dashboardHomeScreenStateHash();

  @$internal
  @override
  $ProviderElement<DashboardHomeScreenState> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DashboardHomeScreenState create(Ref ref) {
    return dashboardHomeScreenState(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DashboardHomeScreenState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DashboardHomeScreenState>(value),
    );
  }
}

String _$dashboardHomeScreenStateHash() =>
    r'af1eed29ce00800ccb91bc0f2f5810b026d9e5ac';
