import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_series_publication.dart';
import 'package:catch_events/domain/private_event_setup_inventory.dart';
import 'package:catch_host_app/events/series/series_dates_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The dates of a weekly event that only the team can see: the host leaves
/// out the ones that are not on, then publishes the rest together. Each date
/// then says how it went.
class HostSeriesDatesSheet extends StatefulWidget {
  const HostSeriesDatesSheet({
    super.key,
    required this.dates,
    required this.state,
    required this.onPublish,
    required this.onDone,
  });

  /// The drafts, soonest first.
  final List<PrivateEventSetupInventoryItem> dates;
  final HostSeriesDatesState state;
  final ValueChanged<List<String>> onPublish;
  final VoidCallback onDone;

  @override
  State<HostSeriesDatesSheet> createState() => _HostSeriesDatesSheetState();
}

class _HostSeriesDatesSheetState extends State<HostSeriesDatesSheet> {
  /// Dates the host leaves as drafts.
  final Set<String> _held = {};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = widget.state;
    final going = [
      for (final date in widget.dates)
        if (!_held.contains(date.eventId)) date.eventId,
    ];
    final failed = state.failed;
    return CatchSheet.standard(
      title: state.done
          ? l10n.hostSeriesDone(count: state.published)
          : l10n.hostSeriesTitle,
      subtitle: state.done ? null : l10n.hostSeriesBody,
      pinFooter: true,
      footer: CatchStack(
        gap: CatchStackGap.g8,
        children: [
          if (!state.done)
            CatchButton(
              key: const ValueKey<String>('host-series-publish'),
              label: l10n.hostSeriesPublish(count: going.length),
              fullWidth: true,
              status: state.sending
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: going.isEmpty ? null : () => widget.onPublish(going),
            ),
          if (state.done && failed.isNotEmpty)
            CatchButton(
              key: const ValueKey<String>('host-series-retry'),
              label: l10n.hostSeriesRetry,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: () => widget.onPublish(failed),
            ),
          if (state.done)
            CatchButton(
              key: const ValueKey<String>('host-series-done'),
              label: l10n.hostSeriesClose,
              fullWidth: true,
              onPressed: widget.onDone,
            ),
        ],
      ),
      child: CatchSection(
        children: [
          for (final date in widget.dates)
            HostSeriesDateRow(
              key: ValueKey<String>('host-series-${date.eventId}'),
              date: date,
              outcome: state.outcomes[date.eventId],
              on: !_held.contains(date.eventId),
              onChanged: state.sending || state.done
                  ? null
                  : (on) => setState(
                      () => on
                          ? _held.remove(date.eventId)
                          : _held.add(date.eventId),
                    ),
            ),
        ],
      ),
    );
  }
}

/// One date: whether it is published with the rest, then how it went.
class HostSeriesDateRow extends StatelessWidget {
  const HostSeriesDateRow({
    super.key,
    required this.date,
    required this.on,
    this.outcome,
    this.onChanged,
  });

  final PrivateEventSetupInventoryItem date;
  final bool on;
  final EventSeriesDateOutcome? outcome;

  /// Null while they go out, and after.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final outcome = this.outcome;
    // The date and time as the event's own place has them.
    final start = DateTime.parse('${date.localDate}T${date.localStartTime}');
    final title = EventFormatters.shortDate(start);
    return CatchIndexRow(
      title: title,
      subtitle: EventFormatters.time(start),
      body: outcome == null ? null : _said(l10n, outcome),
      badge: outcome != null && outcome.isPublished
          ? CatchIndexRowBadge(
              label: l10n.hostSeriesPublished,
              tone: CatchBadgeTone.success,
            )
          : null,
      onTap: null,
      end: outcome != null
          ? const CatchRowEnd.none()
          : CatchRowEnd.control(
              CatchToggleInput(
                key: ValueKey<String>('host-series-on-${date.eventId}'),
                value: on,
                semanticLabel: title,
                contractExemption:
                    'Which dates this publish covers; it is not saved.',
                onChanged: onChanged,
              ),
            ),
    );
  }

  /// Why a date is still a draft; null when it is published.
  static String? _said(AppLocalizations l10n, EventSeriesDateOutcome outcome) =>
      switch (outcome) {
        EventSeriesDateOutcome.published ||
        EventSeriesDateOutcome.alreadyPublished => null,
        EventSeriesDateOutcome.past => l10n.hostSeriesPast,
        EventSeriesDateOutcome.overlaps => l10n.hostSeriesOverlaps,
        EventSeriesDateOutcome.needsTicketLink =>
          l10n.hostSeriesNeedsTicketLink,
        EventSeriesDateOutcome.needsDetails => l10n.hostSeriesNeedsDetails,
        EventSeriesDateOutcome.unavailable => l10n.hostSeriesUnavailable,
        EventSeriesDateOutcome.failed => l10n.hostSeriesFailed,
      };
}
