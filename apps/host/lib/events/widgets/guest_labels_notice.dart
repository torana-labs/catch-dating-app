import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Says why labels are missing: still being worked out, or unreadable, with
/// a retry. The list itself is whole either way.
class HostGuestLabelsNotice extends StatelessWidget {
  const HostGuestLabelsNotice({
    super.key,
    required this.labels,
    required this.onRetry,
  });

  final HostEventGuestLabels labels;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final failed = labels == HostEventGuestLabels.unavailable;
    return CatchStack(
      gap: CatchStackGap.g8,
      align: CatchStackAlign.start,
      children: [
        CatchText(
          failed
              ? l10n.hostsOperationalRosterInsightsUnavailable
              : l10n.hostsOperationalRosterInsightsPreparing,
          key: const ValueKey<String>('host-event-guests-labels-note'),
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        if (failed)
          CatchButton(
            label: l10n.hostsOperationalRosterInsightsRetry,
            variant: CatchButtonVariant.secondary,
            size: CatchButtonSize.sm,
            onPressed: onRetry,
          ),
      ],
    );
  }
}
