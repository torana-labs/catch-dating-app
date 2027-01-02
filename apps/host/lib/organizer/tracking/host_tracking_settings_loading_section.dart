import 'package:catch_host_app/organizer/tracking/host_tracking_settings_input_section.dart';
import 'package:catch_organizers/data/host_tracking_settings_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The tracking settings while they are read: the form's own shape.
class HostTrackingSettingsLoadingSection extends StatelessWidget {
  const HostTrackingSettingsLoadingSection({super.key});

  @override
  Widget build(BuildContext context) => CatchSkeleton.content(
    child: HostTrackingSettingsInputSection(
      current: const HostTrackingSettings(
        organizerId: 'sample',
        revision: 0,
        metaPixelId: null,
        googleMeasurementId: null,
        enabled: false,
        publicationAllowed: false,
        canEdit: true,
        editBlockedReason: '',
      ),
      pending: false,
      onSave:
          ({
            required metaPixelId,
            required googleMeasurementId,
            required enabled,
          }) async {},
      onReload: () {},
    ),
  );
}
