import 'package:catch_host_app/forms/offer_settings_section.dart';
import 'package:catch_host_app/forms/offer_settings_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// An event's offer settings before they are read: the ways to pay as grey
/// shapes, or why they didn't load.
class HostOfferSettingsUnreadBody extends StatelessWidget {
  const HostOfferSettingsUnreadBody({super.key, required this.data});

  /// On its way, or failed.
  final CatchData<HostOfferSettingsMode?> data;

  @override
  Widget build(BuildContext context) => CatchDataBody<HostOfferSettingsMode?>(
    data: data,
    sample: null,
    lane: CatchPageBodySize.reading,
    sectionsBuilder: (mode) => [
      HostOfferSettingsModeSection(
        mode: mode,
        expanded: true,
        editable: true,
        checkoutAvailable: true,
        onSelected: (_) {},
        onChange: () {},
      ),
    ],
  );
}
