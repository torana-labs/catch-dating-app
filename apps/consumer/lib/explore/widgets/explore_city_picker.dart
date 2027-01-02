// architecture: provider-free
import 'package:catch_consumer_app/explore/explore_state.dart';
import 'package:catch_kernel/city_data.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Lists the cities, the current one checked; a city that has not launched
/// says so under its name.
Future<void> showExploreCityPickerSheet({
  required BuildContext context,
  required ExploreCityPickerState state,
  required ValueChanged<CityData> onSelected,
}) async {
  if (!state.enabled || state.cities.isEmpty) return;
  final l10n = context.l10n;
  final picked = await showCatchSelectionSheet<String>(
    context: context,
    title: l10n.exploreExploreCityPickerTextCity,
    value: state.selectedCity.effectiveMarketId,
    items: [
      for (final city in state.cities)
        CatchSelectionMenuItem<String>(
          value: city.effectiveMarketId,
          label: city.label,
          sublabel: exploreCityIsLaunching(city)
              ? l10n.exploreCityLaunchingSoon
              : null,
        ),
    ],
  );
  if (picked == null) return;
  for (final city in state.cities) {
    if (city.effectiveMarketId == picked) {
      onSelected(city);
      return;
    }
  }
}
