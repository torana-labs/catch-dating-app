import 'package:catch_host_app/today/host_today_setup_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What a new host still has to set up, one row a step, with Hide for a host
/// who wants none of it.
class HostTodaySetupSection extends StatelessWidget {
  const HostTodaySetupSection({
    super.key,
    required this.steps,
    required this.onOpen,
    required this.onHide,
    this.hiding = false,
    this.hideError,
  });

  final List<HostTodaySetupStep> steps;
  final ValueChanged<HostTodaySetupStep> onOpen;
  final VoidCallback onHide;
  final bool hiding;

  /// Why the steps could not be hidden.
  final Object? hideError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostTodaySetupTitle,
      action: CatchSectionAction(
        label: l10n.hostTodaySetupHide,
        busy: hiding,
        onPressed: onHide,
      ),
      children: [
        if (hideError case final error?) CatchLocalizedErrorBanner(error),
        for (final step in steps)
          CatchLinkRow(
            key: ValueKey<String>('host-today-setup-${step.name}'),
            title: switch (step) {
              HostTodaySetupStep.people => l10n.hostTodaySetupPeopleTitle,
              HostTodaySetupStep.practice => l10n.hostTodaySetupPracticeTitle,
              HostTodaySetupStep.page => l10n.hostTodaySetupPageTitle,
            },
            support: switch (step) {
              HostTodaySetupStep.people => l10n.hostTodaySetupPeopleBody,
              HostTodaySetupStep.practice => l10n.hostTodaySetupPracticeBody,
              HostTodaySetupStep.page => l10n.hostTodaySetupPageBody,
            },
            onTap: () => onOpen(step),
          ),
      ],
    );
  }
}
