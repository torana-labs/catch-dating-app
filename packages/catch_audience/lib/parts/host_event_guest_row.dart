import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_audience/parts/host_roster_labels.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One guest as a compact list row: the avatar, the name, the nights they
/// have had with the organizer before this one, their labels, and the row's
/// one action, a choice or a chevron. The badge is New on a first night, else the
/// first label; the other labels follow the nights. It draws nothing of its
/// own.
class HostEventGuestRow extends StatelessWidget {
  const HostEventGuestRow({
    super.key,
    required this.name,
    this.photoUrl,
    this.format,
    this.insight,
    this.note,
    this.end,
    this.onTap,
  });

  final String name;
  final String? photoUrl;

  /// The event's format, which tints the New badge.
  final CatchFormat? format;

  /// The guest's row in the roster insight view, when it has one.
  final HostEventRosterInsight? insight;

  /// The caller's words before the history, for example when they asked.
  final String? note;

  /// The row's one action, or a choice under it; null leaves the chevron.
  final CatchRowEnd? end;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final insight = this.insight;
    final firstTime =
        insight?.signals.contains(HostRosterInsightSignal.firstTime) ?? false;
    final history = hostNightsBefore(l10n, insight?.priorAttendedEventCount);
    final labels = hostRosterRowLabels(insight, from: hostGuestListLabels);
    final badge = firstTime
        ? CatchIndexRowBadge(label: l10n.hostEventsGuestNew, format: format)
        : switch (labels.firstOrNull) {
            final label? => hostRosterLabelBadge(l10n, label),
            null => null,
          };
    final subtitle = [
      ?note,
      ?history,
      for (final label in labels.skip(firstTime ? 0 : 1))
        hostRosterLabelText(l10n, label),
    ].join(' · ');
    return CatchIndexRow(
      title: name,
      subtitle: subtitle.isEmpty ? null : subtitle,
      leading: CatchAvatar(
        size: GeneratedCatchSizeTokens.avatarMd,
        name: name,
        imageUrl: photoUrl,
      ),
      badge: badge,
      end:
          end ??
          (onTap == null
              ? const CatchRowEnd.none()
              : const CatchRowEnd.opens()),
      density: CatchIndexRowSize.compact,
      onTap: onTap,
    );
  }
}
