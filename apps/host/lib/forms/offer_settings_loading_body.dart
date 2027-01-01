import 'package:catch_host_app/forms/offer_settings_section.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The ways to pay as grey shapes, while the event's settings are read.
class HostOfferSettingsLoadingBody extends StatelessWidget {
  const HostOfferSettingsLoadingBody({super.key});

  @override
  Widget build(BuildContext context) => CatchPageBody.sections([
    CatchSkeleton.content(
      child: HostOfferSettingsModeSection(
        mode: null,
        expanded: true,
        editable: true,
        checkoutAvailable: true,
        onSelected: (_) {},
        onChange: () {},
      ),
    ),
  ]);
}
