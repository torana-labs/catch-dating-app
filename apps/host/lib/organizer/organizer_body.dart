import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The Organizer tab: what the page still needs, the last thirty days, then
/// the page's notes, money, the team and its tools, and the person's own settings. A row shows
/// only when the signed-in person can use it, and says in its own words how
/// things stand.
class OrganizerBody extends StatelessWidget {
  const OrganizerBody({super.key, required this.state, required this.onAction});

  final OrganizerState state;
  final ValueChanged<OrganizerAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = this.state;
    if (state.accessPending) {
      return const CatchPageBody.screen(
        child: CatchSkeleton.page(CatchSkeletonBlock.rows),
      );
    }
    final nothingOn =
        !state.isOwner && state.can.isEmpty && !state.accessFailed;
    final notices = [
      if (state.accessFailed)
        CatchSection.failed(
          key: const ValueKey<String>('organizer-access-failed'),
          container: CatchSectionVariant.menu,
          message: l10n.loadFailedYourAccess,
          retryLabel: l10n.sharedActionTryAgain,
          onRetry: () => onAction(OrganizerAction.retryAccess),
        ),
      if (state.pageStep != null && state.has(OrganizerPermission.page))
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
    // The team, Settings and Help are open to everyone, so they stay under
    // the message.
    if (nothingOn) {
      return CatchPageBody.screen(
        child: CatchEmptyState.because(
          CatchEmptyReason.locked(
            title: l10n.hostOrganizerTabNothingTitle,
            message: l10n.emptyOrganizerNothingOnForYouBody(
              owner: state.ownerName,
            ),
          ),
          key: const ValueKey<String>('organizer-nothing-on'),
          icon: CatchIcons.locked,
          next: [team, you],
        ),
      );
    }
    if (CatchRootScope.sizeClassOf(context) != CatchWindowSize.expanded) {
      return CatchPageBody.screen(
        children: [...notices, ?numbers, ?page, ?money, team, you],
      );
    }
    return CatchPageBody.screen(
      children: [
        ...notices,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: CatchSpacing.s12,
          children: [
            Expanded(
              child: CatchStack(
                gap: CatchStackGap.g40,
                children: [?money, team],
              ),
            ),
            Expanded(
              child: CatchStack(
                gap: CatchStackGap.g40,
                children: [?numbers, ?page, you],
              ),
            ),
          ],
        ),
      ],
    );
  }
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
      footer: CatchStack(
        direction: CatchStackDirection.row,
        gap: CatchStackGap.g8,
        wrap: true,
        children: [
          if (!waitsForOwner)
            CatchButton(
              label: state.pageStarted
                  ? l10n.hostOrganizerTabPageFinishAction
                  : l10n.hostOrganizerTabPageStartAction,
              variant: CatchButtonVariant.secondary,
              size: CatchButtonSize.sm,
              onPressed: () => onAction(OrganizerAction.editPage),
            ),
          CatchButton(
            key: const ValueKey<String>('organizer-journey'),
            label: l10n.hostJourneyTitle,
            variant: CatchButtonVariant.quiet,
            size: CatchButtonSize.sm,
            onPressed: () => onAction(OrganizerAction.journey),
          ),
        ],
      ),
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
    if (state.numbers == OrganizerNumbers.failed) {
      return CatchSection.failed(
        key: const ValueKey<String>('organizer-numbers-failed'),
        container: CatchSectionVariant.menu,
        title: l10n.hostOrganizerLastThirtyDaysTitle,
        message: l10n.loadFailedYourNumbers,
        retryLabel: l10n.sharedActionTryAgain,
        onRetry: () => onAction(OrganizerAction.retryNumbers),
      );
    }
    return CatchSection(
      container: CatchSectionVariant.menu,
      title: l10n.hostOrganizerLastThirtyDaysTitle,
      dividers: CatchSectionPlacement.none,
      whenEmpty: CatchEmptyReason.fillsItself(
        title: l10n.emptyOrganizerNumbersTitle,
      ),
      children: [
        if (state.numbers == OrganizerNumbers.loading)
          CatchSkeleton.content(
            child: OrganizerStatGrid(
              stats: [
                for (final kind in OrganizerStatKind.values)
                  if (state.has(
                    kind == OrganizerStatKind.ticketSales
                        ? OrganizerPermission.sales
                        : OrganizerPermission.events,
                  ))
                    OrganizerStat(kind: kind, value: 0),
              ],
            ),
          )
        else if (state.numbers != OrganizerNumbers.none)
          OrganizerStatGrid(
            stats: state.stats,
            onOpen: () => onAction(OrganizerAction.insights),
          ),
      ],
    );
  }
}

/// The figures two to a row in equal widths; a lone one takes the row. Each
/// opens Insights.
class OrganizerStatGrid extends StatelessWidget {
  const OrganizerStatGrid({super.key, required this.stats, this.onOpen});

  final List<OrganizerStat> stats;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      children: [
        for (var start = 0; start < stats.length; start += 2)
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              for (final stat in stats.skip(start).take(2))
                HostAnalyticsMetricTile(
                  key: ValueKey<String>('organizer-stat-${stat.kind.name}'),
                  label: switch (stat.kind) {
                    OrganizerStatKind.bookings =>
                      l10n.hostOrganizerStatBookings,
                    OrganizerStatKind.ticketSales =>
                      l10n.hostOrganizerStatTicketSales,
                    OrganizerStatKind.followers =>
                      l10n.hostOrganizerStatFollowers,
                    OrganizerStatKind.pageVisits =>
                      l10n.hostOrganizerStatPageVisits,
                  },
                  value: stat.value,
                  previousValue: stat.previousValue,
                  currencyCode: stat.currencyCode,
                  onPress: onOpen,
                ),
              if (stats.length > 1 && stats.length - start == 1)
                const CatchStack(children: []),
            ],
          ),
      ],
    );
  }
}

/// One door out of the tab: what it is, how it stands, and a short value.
class OrganizerDoorRow extends StatelessWidget {
  const OrganizerDoorRow({
    super.key,
    required this.id,
    required this.title,
    required this.note,
    required this.onTap,
    this.end = const CatchRowEnd.opens(),
  });

  final String id;
  final String title;
  final String note;
  final CatchRowEnd end;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CatchIndexRow(
    key: ValueKey<String>('organizer-row-$id'),
    title: title,
    subtitle: note,
    end: end,
    onTap: onTap,
  );
}

CatchRowEnd _badge(String label, CatchBadgeTone tone) =>
    CatchRowEnd.valueBadge(CatchIndexRowBadge(label: label, tone: tone));

/// The end of a row for something connected: whether it works, or that it
/// needs fixing. While it is being read the row only opens.
CatchRowEnd _connectionEnd(
  AppLocalizations l10n,
  OrganizerConnection? connection,
) => switch (connection) {
  null => const CatchRowEnd.opens(),
  OrganizerConnection.missing => CatchRowEnd.value(
    l10n.hostOrganizerTabNotSetUp,
  ),
  OrganizerConnection.unfinished => _badge(
    l10n.hostOrganizerTabToDo,
    CatchBadgeTone.warning,
  ),
  OrganizerConnection.ready => CatchRowEnd.value(
    l10n.hostOrganizerTabConnected,
  ),
  OrganizerConnection.broken => _badge(
    l10n.hostOrganizerTabFix,
    CatchBadgeTone.danger,
  ),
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
      container: CatchSectionVariant.menu,
      title: l10n.hostOrganizerPageTitle,
      children: [
        OrganizerDoorRow(
          id: 'notes',
          title: l10n.organizerPageNotes,
          note: l10n.hostOrganizerTabNotesNote,
          end: CatchRowEnd.value(
            notes == 0 ? l10n.hostOrganizerTabNone : '$notes',
          ),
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
      container: CatchSectionVariant.menu,
      title: l10n.hostOrganizerTabMoneyTitle,
      children: [
        if (money)
          OrganizerDoorRow(
            id: 'payments',
            title: l10n.hostOrganizerTabPaidTitle,
            note: provider == null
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
            end: _connectionEnd(l10n, state.payments),
            onTap: () => onAction(OrganizerAction.payments),
          ),
        if (state.has(OrganizerPermission.sales))
          OrganizerDoorRow(
            id: 'sales',
            title: l10n.hostSalesTitle,
            note: state.refundsToMake > 0
                ? l10n.hostOrganizerTabSalesRefunds(count: state.refundsToMake)
                : state.refundsUnread
                ? l10n.loadFailedRefundsToMake
                : state.nothingSold
                ? l10n.hostOrganizerTabSalesNone
                : l10n.hostOrganizerTabSalesNote,
            end: state.refundsToMake > 0
                ? _badge(l10n.hostOrganizerTabToDo, CatchBadgeTone.warning)
                : const CatchRowEnd.opens(),
            onTap: () => onAction(OrganizerAction.sales),
          ),
        if (money)
          OrganizerDoorRow(
            id: 'memberships',
            title: l10n.hostOrganizerRowMemberships,
            note: members == null || members == 0
                ? l10n.hostOrganizerTabMembershipsNone
                : l10n.hostOrganizerTabMembers(count: members),
            end: plans == null
                ? const CatchRowEnd.opens()
                : CatchRowEnd.value(
                    plans == 0
                        ? l10n.hostOrganizerTabNone
                        : l10n.hostOrganizerTabPlans(count: plans),
                  ),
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
    final day = DateFormat.MMMd(l10n.localeName);
    final open = bill?.status == HostOrganizerBillStatus.sent;
    final overdue = open && now != null && bill!.isOverdueAt(now);
    return OrganizerDoorRow(
      id: 'bill',
      title: l10n.hostOrganizerTabBillTitle,
      note: open && dueAt != null
          ? l10n.hostOrganizerTabBillDue(
              period: DateFormat.MMMM(l10n.localeName).format(bill!.month),
              date: day.format(dueAt),
            )
          : switch (state.trial?.state) {
              HostTrialState.notStarted ||
              HostTrialState.scheduled => l10n.hostOrganizerTabTrialNotStarted,
              HostTrialState.active when trialEnds != null =>
                l10n.hostOrganizerBillTrialEnds(date: day.format(trialEnds)),
              _ => l10n.hostOrganizerTabBillNote,
            },
      end: !open
          ? const CatchRowEnd.opens()
          : _badge(
              overdue
                  ? l10n.hostOrganizerBillOverdue
                  : l10n.hostOrganizerBillDue,
              overdue ? CatchBadgeTone.danger : CatchBadgeTone.warning,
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
      container: CatchSectionVariant.menu,
      title: l10n.hostOrganizerTabTeamTitle,
      children: [
        OrganizerDoorRow(
          id: 'team',
          title: l10n.hostOrganizerRowTeam,
          note: !state.isOwner
              ? l10n.hostOrganizerTabTeamHost
              : alone
              ? l10n.hostOrganizerTabTeamAlone
              : l10n.hostOrganizerTabTeamOwner,
          end: CatchRowEnd.value(
            alone
                ? l10n.hostOrganizerTabTeamJustYou
                : l10n.hostOrganizerRowTeamCount(count: state.teamCount),
          ),
          onTap: () => onAction(OrganizerAction.team),
        ),
        if (state.has(OrganizerPermission.messages))
          OrganizerDoorRow(
            id: 'whatsapp',
            title: l10n.hostWhatsappTitle,
            note: switch (state.whatsapp) {
              OrganizerConnection.ready => l10n.hostOrganizerTabWhatsappReady,
              OrganizerConnection.unfinished =>
                l10n.hostOrganizerTabWhatsappStep,
              OrganizerConnection.broken => l10n.hostOrganizerTabWhatsappBroken,
              OrganizerConnection.missing ||
              null => l10n.hostOrganizerTabWhatsappNone,
            },
            end: _connectionEnd(l10n, state.whatsapp),
            onTap: () => onAction(OrganizerAction.whatsapp),
          ),
        if (state.can.isNotEmpty)
          OrganizerDoorRow(
            id: 'agents',
            title: l10n.hostOrganizerSettingsAgents,
            note: l10n.hostOrganizerTabAgentsNote,
            end: agents == null
                ? const CatchRowEnd.opens()
                : CatchRowEnd.value(
                    agents == 0 ? l10n.hostOrganizerTabNone : '$agents',
                  ),
            onTap: () => onAction(OrganizerAction.agents),
          ),
        if (state.showsWebAddress)
          OrganizerDoorRow(
            id: 'web-address',
            title: l10n.hostWebAddressTitle,
            note:
                state.webAddress?.address?.hostname ??
                l10n.hostWebAddressRowNote,
            end: _connectionEnd(l10n, state.webAddressConnection),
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
      container: CatchSectionVariant.menu,
      title: l10n.hostOrganizerYouTitle,
      children: [
        OrganizerDoorRow(
          id: 'settings',
          title: l10n.hostOrganizerRowSettings,
          note: l10n.hostOrganizerTabSettingsNote,
          end: CatchRowEnd.value(state.accountName),
          onTap: () => onAction(OrganizerAction.settings),
        ),
        OrganizerDoorRow(
          id: 'help',
          title: l10n.hostOrganizerRowHelp,
          note: l10n.hostOrganizerTabHelpNote,
          onTap: () => onAction(OrganizerAction.help),
        ),
      ],
    );
  }
}
