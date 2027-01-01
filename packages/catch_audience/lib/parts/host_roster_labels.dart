import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';

/// The labels a guest list row can carry, most useful first. Left out:
/// first-timers, whom the row's New badge names; returning guests, whose
/// nights the row counts; and guests known only to have paid once.
const hostGuestListLabels = [
  HostRosterInsightSignal.member,
  HostRosterInsightSignal.highImpactAdvocate,
  HostRosterInsightSignal.topCatchSpender,
  HostRosterInsightSignal.reEngaging,
  HostRosterInsightSignal.needsConfirmation,
  HostRosterInsightSignal.regular,
  HostRosterInsightSignal.reliable,
  HostRosterInsightSignal.advocate,
];

/// The labels that help greet someone who has arrived. What a guest spends
/// and whether they tend to miss nights stay off a phone the guest can see.
const hostDoorLabels = [
  HostRosterInsightSignal.member,
  HostRosterInsightSignal.highImpactAdvocate,
  HostRosterInsightSignal.reEngaging,
  HostRosterInsightSignal.regular,
  HostRosterInsightSignal.advocate,
];

/// The most labels one row shows.
const hostRosterRowLabelLimit = 3;

/// The labels of [from] a guest has, in that order and at most
/// [hostRosterRowLabelLimit]. A guest whose history is not worked out yet
/// can only be a member, which does not depend on it.
List<HostRosterInsightSignal> hostRosterRowLabels(
  HostEventRosterInsight? insight, {
  required List<HostRosterInsightSignal> from,
}) {
  if (insight == null) return const [];
  final ready = insight.availability == HostRosterInsightAvailability.ready;
  return [
    for (final label in from)
      if (insight.signals.contains(label) &&
          (ready || label == HostRosterInsightSignal.member))
        label,
  ].take(hostRosterRowLabelLimit).toList(growable: false);
}

/// "10 nights with you": the nights before this one, in the same words on
/// the guest list and at the door. Nothing for a first night, which the
/// row's New badge names.
String? hostNightsBefore(AppLocalizations l10n, int? nights) =>
    nights == null || nights <= 0
    ? null
    : l10n.doorGuestNightsBefore(count: nights);

/// The words of one label.
String hostRosterLabelText(
  AppLocalizations l10n,
  HostRosterInsightSignal label,
) => switch (label) {
  HostRosterInsightSignal.firstTime =>
    l10n.hostsOperationalRosterInsightFirstTime,
  HostRosterInsightSignal.returning =>
    l10n.hostsOperationalRosterInsightReturning,
  HostRosterInsightSignal.regular => l10n.hostsOperationalRosterInsightRegular,
  HostRosterInsightSignal.reEngaging =>
    l10n.hostsOperationalRosterInsightReEngaging,
  HostRosterInsightSignal.reliable =>
    l10n.hostsOperationalRosterInsightReliable,
  HostRosterInsightSignal.needsConfirmation =>
    l10n.hostsOperationalRosterInsightNeedsConfirmation,
  HostRosterInsightSignal.advocate =>
    l10n.hostsOperationalRosterInsightAdvocate,
  HostRosterInsightSignal.highImpactAdvocate =>
    l10n.hostsOperationalRosterInsightHighImpactAdvocate,
  HostRosterInsightSignal.knownCatchSpender =>
    l10n.hostsOperationalRosterInsightCatchSpender,
  HostRosterInsightSignal.topCatchSpender =>
    l10n.hostsOperationalRosterInsightTopCatchSpender,
  HostRosterInsightSignal.member => l10n.membershipsBadgeMember,
};

/// A label as the badge beside a guest's name.
CatchIndexRowBadge hostRosterLabelBadge(
  AppLocalizations l10n,
  HostRosterInsightSignal label,
) => CatchIndexRowBadge(
  label: hostRosterLabelText(l10n, label),
  tone: switch (label) {
    HostRosterInsightSignal.firstTime ||
    HostRosterInsightSignal.returning ||
    HostRosterInsightSignal.knownCatchSpender => CatchBadgeTone.neutral,
    // Good news is mint. Yellow is for a guest the host should look at.
    HostRosterInsightSignal.regular ||
    HostRosterInsightSignal.reliable ||
    HostRosterInsightSignal.advocate ||
    HostRosterInsightSignal.highImpactAdvocate ||
    HostRosterInsightSignal.topCatchSpender ||
    HostRosterInsightSignal.member => CatchBadgeTone.success,
    HostRosterInsightSignal.reEngaging ||
    HostRosterInsightSignal.needsConfirmation => CatchBadgeTone.warning,
  },
);
