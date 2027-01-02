import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_kernel/city_data.dart';

/// One city setup offers.
class SetupCityOption {
  const SetupCityOption({
    required this.marketId,
    required this.label,
    required this.live,
  });

  /// What the profile stores: the catalog market id.
  final String marketId;
  final String label;

  /// False for a city that is launching soon.
  final bool live;
}

/// Setup step 4, City: the live cities, then the ones launching soon, then
/// somewhere else (no city).
class SetupCityState {
  const SetupCityState({
    required this.options,
    required this.selected,
    required this.somewhereElse,
    required this.ticketReminders,
    required this.followedOrganizerUpdates,
    required this.isSaving,
    required this.saveErrorMessage,
  });

  /// Lists [liveCities] (the configured list a profile can pick) before the
  /// catalog's waitlisted and launching cities.
  factory SetupCityState.from({
    required List<CityData> liveCities,
    required String? selectedMarketId,
    required bool somewhereElse,
    required bool ticketReminders,
    required bool followedOrganizerUpdates,
    required bool isSaving,
    required String? saveErrorMessage,
  }) {
    final live = [
      for (final city in liveCities)
        if (city.profileSelectable && _marketIdOf(city) != null)
          SetupCityOption(
            marketId: _marketIdOf(city)!,
            label: city.label,
            live: true,
          ),
    ];
    final liveIds = live.map((option) => option.marketId).toSet();
    final soon = [
      for (final city in defaultCityOptions)
        if (_launchingSoon.contains(city.lifecycle) &&
            !liveIds.contains(city.effectiveMarketId))
          SetupCityOption(
            marketId: city.effectiveMarketId,
            label: city.label,
            live: false,
          ),
    ];
    final options = [...live, ...soon];
    return SetupCityState(
      options: options,
      selected: options
          .where((option) => option.marketId == selectedMarketId)
          .firstOrNull,
      somewhereElse: somewhereElse,
      ticketReminders: ticketReminders,
      followedOrganizerUpdates: followedOrganizerUpdates,
      isSaving: isSaving,
      saveErrorMessage: saveErrorMessage,
    );
  }

  static const _launchingSoon = {'waitlist', 'launching'};

  final List<SetupCityOption> options;
  final SetupCityOption? selected;
  final bool somewhereElse;
  final bool ticketReminders;
  final bool followedOrganizerUpdates;
  final bool isSaving;
  final String? saveErrorMessage;

  /// The cities with events today, then the ones still to come.
  List<SetupCityOption> get open =>
      options.where((option) => option.live).toList();
  List<SetupCityOption> get soon =>
      options.where((option) => !option.live).toList();

  bool get hasPick => selected != null || somewhereElse;

  /// Whether the pick has events today; drives the finishing action's words.
  bool get pickIsLive => selected?.live ?? false;

  bool get canSubmit => hasPick && !isSaving;
}

String? _marketIdOf(CityData city) {
  if (city.marketId.isNotEmpty) return city.marketId;
  return cityOptionByName(city.name)?.effectiveMarketId;
}
