import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The Organizer tab: what the page still needs, the last thirty days, then
/// the page's notes, money, the team and its tools, and the person's own settings. A row shows
/// only when the signed-in person can use it, and says in its own words how
/// things stand.
class OrganizerBody extends StatelessWidget {
  const OrganizerBody({
    super.key,
    required this.state,
    required this.onAction,
    this.linkNotCopied = false,
  });

  final OrganizerState state;
  final ValueChanged<OrganizerAction> onAction;

  /// The last tap on the page's link copied nothing.
  final bool linkNotCopied;

  @override
  Widget build(BuildContext context) {
    final state = this.state;
    final notices = [
      if (linkNotCopied)
        CatchNotice.inline(
          tone: CatchNoticeTone.danger,
          body: context.l10n.hostOrganizerTabLinkNotCopied,
        ),
      if (!state.isOwner && !state.accessPending && state.can.isEmpty)
        OrganizerNothingOnNotice(state: state)
      else if (state.pageStep != null && state.has(OrganizerPermission.page))
        OrganizerPageNotice(state: state, onAction: onAction),
    ];
    final numbers = state.numbers == OrganizerNumbers.hidden
        ? null
        : OrganizerNumbersSection(state: state, onAction: onAction);
    final page = state.has(OrganizerPermission.page)
        ? OrganizerPageSection(state: state, onAction: onAction)
        : null;
    final money =
        state.has(OrganizerPermission.money) ||
            state.has(OrganizerPermission.sales)
        ? OrganizerMoneySection(state: state, onAction: onAction)
        : null;
    final team = OrganizerTeamSection(state: state, onAction: onAction);
    final you = OrganizerYouSection(state: state, onAction: onAction);
    return CatchPageBody.sections(
      [...notices, ?numbers, ?page, ?money],
      aside: [team, you],
    );
  }
}

/// Tells a host with every switch off who can turn one on.
class OrganizerNothingOnNotice extends StatelessWidget {
  const OrganizerNothingOnNotice({super.key, required this.state});

  final OrganizerState state;

  @override
  Widget build(BuildContext context) => CatchNotice.inline(
    key: const ValueKey<String>('organizer-nothing-on'),
    title: context.l10n.hostOrganizerTabNothingTitle,
    body: context.l10n.hostOrganizerTabNothingBody(
      owner: state.ownerName,
      organizer: state.organizer.name,
    ),
    tone: CatchNoticeTone.neutral,
    icon: CatchIcons.locked,
  );
}

/// The page guests can't see yet, and what it needs next.
class OrganizerPageNotice extends StatelessWidget {
  const OrganizerPageNotice({
    super.key,
    required this.state,
    required this.onAction,
  });

  final OrganizerState state;
  final ValueChanged<OrganizerAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // A host can finish the page but not turn it on.
    final waitsForOwner =
        state.pageStep == OrganizerPageStep.show && !state.isOwner;
    return CatchNotice.inline(
      key: const ValueKey<String>('organizer-page-notice'),
      title: state.pageStarted
          ? l10n.hostOrganizerTabPageAlmost
          : l10n.hostOrganizerTabPageStart,
      body: switch (state.pageStep) {
        OrganizerPageStep.words => l10n.hostOrganizerTabPageNextWords,
        OrganizerPageStep.pictures => l10n.hostOrganizerTabPageNextPictures,
        _ when waitsForOwner => l10n.hostOrganizerTabPageNextOwner(
          owner: state.ownerName,
        ),
        _ => l10n.hostOrganizerTabPageNextShow,
      },
      tone: CatchNoticeTone.neutral,
      actions: [
        if (!waitsForOwner)
          CatchNoticeAction(
            label: state.pageStarted
                ? l10n.hostOrganizerTabPageFinishAction
                : l10n.hostOrganizerTabPageStartAction,
            onPressed: () => onAction(OrganizerAction.editPage),
          ),
        CatchNoticeAction(
          key: const ValueKey<String>('organizer-journey'),
          label: l10n.hostJourneyTitle,
          onPressed: () => onAction(OrganizerAction.journey),
        ),
      ],
    );
  }
}

/// The last thirty days, or why there are no figures yet.
class OrganizerNumbersSection extends StatelessWidget {
  const OrganizerNumbersSection({
    super.key,
    required this.state,
    required this.onAction,
  });

  final OrganizerState state;
  final ValueChanged<OrganizerAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final events = state.has(OrganizerPermission.events);
    return CatchSection(
      title: l10n.hostOrganizerLastThirtyDaysTitle,
      dividers: CatchSectionPlacement.none,
      children: [
        switch (state.numbers) {
          OrganizerNumbers.failed => CatchNotice.inline(
            key: const ValueKey<String>('organizer-numbers-failed'),
            title: l10n.hostOrganizerTabNumbersFailedTitle,
            body: l10n.hostOrganizerTabNumbersFailedBody,
            tone: CatchNoticeTone.warning,
            actions: [
              CatchNoticeAction.reload(
                label: l10n.hostOrganizerRetry,
                onPressed: () => onAction(OrganizerAction.retryNumbers),
              ),
            ],
          ),
          OrganizerNumbers.none => CatchNotice.inline(
            key: const ValueKey<String>('organizer-numbers-none'),
            title: l10n.hostOrganizerTabNumbersNoneTitle,
            body: l10n.hostOrganizerTabNumbersNoneBody,
            tone: CatchNoticeTone.neutral,
            actions: [
              if (events)
                CatchNoticeAction(
                  label: l10n.hostOrganizerTabNumbersNoneAction,
                  onPressed: () => onAction(OrganizerAction.createEvent),
                ),
            ],
          ),
          OrganizerNumbers.loading => CatchSkeleton.content(
            child: OrganizerStatGrid(
              stats: [
                for (final kind in OrganizerStatKind.values)
                  if (kind == OrganizerStatKind.ticketSales
                      ? state.has(OrganizerPermission.sales)
                      : events)
                    OrganizerStat(kind: kind, value: 0),
              ],
            ),
          ),
          OrganizerNumbers.hidden ||
          OrganizerNumbers.ready => OrganizerStatGrid(
            stats: state.stats,
            onOpen: () => onAction(OrganizerAction.insights),
          ),
        },
      ],
    );
  }
}

/// The organizer's numbers. Each opens Insights.
class OrganizerStatGrid extends StatelessWidget {
  const OrganizerStatGrid({super.key, required this.stats, this.onOpen});

  final List<OrganizerStat> stats;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchMetricSection(
      children: [
        for (final stat in stats)
          HostAnalyticsMetricTile(
            key: ValueKey<String>('organizer-stat-${stat.kind.name}'),
            label: switch (stat.kind) {
              OrganizerStatKind.bookings => l10n.hostOrganizerStatBookings,
              OrganizerStatKind.ticketSales =>
                l10n.hostOrganizerStatTicketSales,
              OrganizerStatKind.followers => l10n.hostOrganizerStatFollowers,
              OrganizerStatKind.pageVisits => l10n.hostOrganizerStatPageVisits,
            },
            value: stat.value,
            previousValue: stat.previousValue,
            currencyCode: stat.currencyCode,
            onPress: onOpen,
          ),
      ],
    );
  }
}

/// How something connected stands while all is well. Nothing while it is being
/// read.
String? _connectionValue(
  AppLocalizations l10n,
  OrganizerConnection? connection,
) => switch (connection) {
  OrganizerConnection.missing => l10n.hostOrganizerTabNotSetUp,
  OrganizerConnection.ready => l10n.hostOrganizerTabConnected,
  _ => null,
};

/// What something connected still needs.
CatchIndexRowBadge? _connectionBadge(
  AppLocalizations l10n,
  OrganizerConnection? connection,
) => switch (connection) {
  OrganizerConnection.unfinished => CatchIndexRowBadge(
    label: l10n.hostOrganizerTabToDo,
    tone: CatchBadgeTone.warning,
  ),
  OrganizerConnection.broken => CatchIndexRowBadge(
    label: l10n.hostOrganizerTabFix,
    tone: CatchBadgeTone.danger,
  ),
  _ => null,
};

/// What the team keeps on the public page between edits: its notes.
class OrganizerPageSection extends StatelessWidget {
  const OrganizerPageSection({
    super.key,
    required this.state,
    required this.onAction,
  });

  final OrganizerState state;
  final ValueChanged<OrganizerAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final notes = state.organizer.notes.length;
    return CatchSection(
      title: l10n.hostOrganizerPageTitle,
      children: [
        CatchLinkRow(
          key: const ValueKey<String>('organizer-row-notes'),
          title: l10n.organizerPageNotes,
          support: l10n.hostOrganizerTabNotesNote,
          value: notes == 0 ? l10n.hostOrganizerTabNone : '$notes',
          onTap: () => onAction(OrganizerAction.pageNotes),
        ),
      ],
    );
  }
}

/// Getting paid, sales, memberships and the plan, for those who see money.
class OrganizerMoneySection extends StatelessWidget {
  const OrganizerMoneySection({
    super.key,
    required this.state,
    required this.onAction,
  });

  final OrganizerState state;
  final ValueChanged<OrganizerAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = this.state;
    final money = state.has(OrganizerPermission.money);
    final provider = state.paymentsProvider;
    final members = state.memberCount;
    final plans = state.planCount;
    return CatchSection(
      title: l10n.hostOrganizerTabMoneyTitle,
      children: [
        if (money)
          CatchLinkRow(
            key: const ValueKey<String>('organizer-row-payments'),
            title: l10n.hostOrganizerTabPaidTitle,
            support: provider == null
                ? l10n.hostOrganizerTabPaidOther
                : switch (state.payments) {
                    null => l10n.hostOrganizerTabPaidOther,
                    OrganizerConnection.missing =>
                      l10n.hostOrganizerTabPaidConnect(provider: provider),
                    OrganizerConnection.unfinished =>
                      l10n.hostOrganizerTabPaidConnecting(provider: provider),
                    OrganizerConnection.ready => l10n.hostOrganizerTabPaidReady(
                      provider: provider,
                    ),
                    OrganizerConnection.broken =>
                      l10n.hostOrganizerTabPaidBroken(provider: provider),
                  },
            value: _connectionValue(l10n, state.payments),
            badge: _connectionBadge(l10n, state.payments),
            onTap: () => onAction(OrganizerAction.payments),
          ),
        if (state.has(OrganizerPermission.sales))
          CatchLinkRow(
            key: const ValueKey<String>('organizer-row-sales'),
            title: l10n.hostSalesTitle,
            support: state.refundsToMake > 0
                ? l10n.hostOrganizerTabSalesRefunds(count: state.refundsToMake)
                : state.nothingSold
                ? l10n.hostOrganizerTabSalesNone
                : l10n.hostOrganizerTabSalesNote,
            badge: state.refundsToMake > 0
                ? CatchIndexRowBadge(
                    label: l10n.hostOrganizerTabToDo,
                    tone: CatchBadgeTone.warning,
                  )
                : null,
            onTap: () => onAction(OrganizerAction.sales),
          ),
        if (money)
          CatchLinkRow(
            key: const ValueKey<String>('organizer-row-memberships'),
            title: l10n.hostOrganizerRowMemberships,
            support: members == null || members == 0
                ? l10n.hostOrganizerTabMembershipsNone
                : l10n.hostOrganizerTabMembers(count: members),
            value: plans == null
                ? null
                : plans == 0
                ? l10n.hostOrganizerTabNone
                : l10n.hostOrganizerTabPlans(count: plans),
            onTap: () => onAction(OrganizerAction.memberships),
          ),
        if (state.isOwner) OrganizerBillRow(state: state, onAction: onAction),
      ],
    );
  }
}

/// The platform plan and bill, without an amount: what the bill is for and
/// when it is due.
class OrganizerBillRow extends StatelessWidget {
  const OrganizerBillRow({
    super.key,
    required this.state,
    required this.onAction,
  });

  final OrganizerState state;
  final ValueChanged<OrganizerAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bill = state.bill;
    final now = state.now;
    final trialEnds = state.trial?.endsAt;
    final dueAt = bill?.dueAt;
    const day = AppTimeFormatters.monthDay;
    final open = bill?.status == HostOrganizerBillStatus.sent;
    final overdue = open && now != null && bill!.isOverdueAt(now);
    return CatchLinkRow(
      key: const ValueKey<String>('organizer-row-bill'),
      title: l10n.hostOrganizerTabBillTitle,
      support: open && dueAt != null
          ? l10n.hostOrganizerTabBillDue(
              period: DateFormat.MMMM(l10n.localeName).format(bill!.month),
              date: day(dueAt),
            )
          : switch (state.trial?.state) {
              HostTrialState.notStarted ||
              HostTrialState.scheduled => l10n.hostOrganizerTabTrialNotStarted,
              HostTrialState.active when trialEnds != null =>
                l10n.hostOrganizerBillTrialEnds(date: day(trialEnds)),
              _ => l10n.hostOrganizerTabBillNote,
            },
      badge: !open
          ? null
          : CatchIndexRowBadge(
              label: overdue
                  ? l10n.hostOrganizerBillOverdue
                  : l10n.hostOrganizerBillDue,
              tone: overdue ? CatchBadgeTone.danger : CatchBadgeTone.warning,
            ),
      onTap: () => onAction(OrganizerAction.bill),
    );
  }
}

/// The team, WhatsApp and connected agents.
class OrganizerTeamSection extends StatelessWidget {
  const OrganizerTeamSection({
    super.key,
    required this.state,
    required this.onAction,
  });

  final OrganizerState state;
  final ValueChanged<OrganizerAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final alone = state.teamCount <= 1;
    final agents = state.agentCount;
    return CatchSection(
      title: l10n.hostOrganizerTabTeamTitle,
      children: [
        CatchLinkRow(
          key: const ValueKey<String>('organizer-row-team'),
          title: l10n.hostOrganizerRowTeam,
          support: !state.isOwner
              ? l10n.hostOrganizerTabTeamHost
              : alone
              ? l10n.hostOrganizerTabTeamAlone
              : l10n.hostOrganizerTabTeamOwner,
          value: alone
              ? l10n.hostOrganizerTabTeamJustYou
              : l10n.hostOrganizerRowTeamCount(count: state.teamCount),
          onTap: () => onAction(OrganizerAction.team),
        ),
        if (state.has(OrganizerPermission.messages))
          CatchLinkRow(
            key: const ValueKey<String>('organizer-row-whatsapp'),
            title: l10n.hostWhatsappTitle,
            support: switch (state.whatsapp) {
              OrganizerConnection.ready => l10n.hostOrganizerTabWhatsappReady,
              OrganizerConnection.unfinished =>
                l10n.hostOrganizerTabWhatsappStep,
              OrganizerConnection.broken => l10n.hostOrganizerTabWhatsappBroken,
              OrganizerConnection.missing ||
              null => l10n.hostOrganizerTabWhatsappNone,
            },
            value: _connectionValue(l10n, state.whatsapp),
            badge: _connectionBadge(l10n, state.whatsapp),
            onTap: () => onAction(OrganizerAction.whatsapp),
          ),
        if (state.can.isNotEmpty)
          CatchLinkRow(
            key: const ValueKey<String>('organizer-row-agents'),
            title: l10n.hostOrganizerSettingsAgents,
            support: l10n.hostOrganizerTabAgentsNote,
            value: agents == null
                ? null
                : agents == 0
                ? l10n.hostOrganizerTabNone
                : '$agents',
            onTap: () => onAction(OrganizerAction.agents),
          ),
        if (state.showsWebAddress)
          CatchLinkRow(
            key: const ValueKey<String>('organizer-row-web-address'),
            title: l10n.hostWebAddressTitle,
            support:
                state.webAddress?.address?.hostname ??
                l10n.hostWebAddressRowNote,
            value: _connectionValue(l10n, state.webAddressConnection),
            badge: _connectionBadge(l10n, state.webAddressConnection),
            onTap: () => onAction(OrganizerAction.webAddress),
          ),
      ],
    );
  }
}

/// The person's own settings, and help.
class OrganizerYouSection extends StatelessWidget {
  const OrganizerYouSection({
    super.key,
    required this.state,
    required this.onAction,
  });

  final OrganizerState state;
  final ValueChanged<OrganizerAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostOrganizerYouTitle,
      children: [
        CatchLinkRow(
          key: const ValueKey<String>('organizer-row-settings'),
          title: l10n.hostOrganizerRowSettings,
          support: l10n.hostOrganizerTabSettingsNote,
          value: state.accountName,
          onTap: () => onAction(OrganizerAction.settings),
        ),
        CatchLinkRow(
          key: const ValueKey<String>('organizer-row-help'),
          title: l10n.hostOrganizerRowHelp,
          support: l10n.hostOrganizerTabHelpNote,
          onTap: () => onAction(OrganizerAction.help),
        ),
      ],
    );
  }
}
