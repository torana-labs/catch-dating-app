import 'package:catch_consumer_app/explore/explore_view_model.dart';
import 'package:catch_consumer_app/home/dashboard_full_view_model.dart';
import 'package:catch_discovery/data/event_discovery_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'near_you_events.g.dart';

/// Real events this week, and the city to name over them when it is not the
/// guest's own.
typedef NearYouEvents = ({
  String? city,
  DashboardSectionModel<List<Event>> events,
});

/// What to offer on a page that has nothing of its own: this week's events in
/// [marketId], else in the guest's own city, else in the city Explore shows.
///
/// It is the read behind Home's "This week near you", so a page opened from
/// Home shares its cache.
@riverpod
NearYouEvents nearYouEvents(Ref ref, {String? marketId}) {
  final now = ref.watch(dashboardNowProvider);
  String market;
  String? city;
  if (marketId != null) {
    market = marketId;
    city = cityLabel(marketId);
  } else {
    final profile = catchAsyncStateFromAsyncValue(
      ref.watch(watchUserProfileProvider),
    );
    if (profile.isLoading) {
      return (city: null, events: const DashboardSectionModel.loading());
    }
    final own = cityOptionByName(profile.value?.city);
    if (own != null) {
      market = own.effectiveMarketId;
    } else {
      final explored = ref.watch(selectedExploreCityProvider);
      market = explored.effectiveMarketId;
      city = explored.label;
    }
  }
  final events = DashboardSectionModel<List<Event>>.from(
    ref.watch(discoverableEventsProvider(dashboardWeekQuery(market, now))),
  );
  return (
    city: city,
    events: switch (events.data) {
      null => events,
      final data => DashboardSectionModel.data(
        openDashboardEvents(data, now: now, limit: dashboardHomeNearYouLimit),
      ),
    },
  );
}
