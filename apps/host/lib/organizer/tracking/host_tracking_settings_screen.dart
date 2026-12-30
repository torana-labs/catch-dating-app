import 'package:catch_host_app/organizer/tracking/host_tracking_settings_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Meta Pixel and Google Analytics on a screen of its own. No row opens it
/// until tracking can be turned on.
/// @feature organizer-tracking
class HostTrackingSettingsScreen extends StatelessWidget {
  const HostTrackingSettingsScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-tracking-settings-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
          title: l10n.hostsTrackingSettingsTitle,
        ),
        body: CatchPageBody.screen(
          child: HostTrackingSettingsSection(organizerId: organizerId),
        ),
      ),
    );
  }
}
