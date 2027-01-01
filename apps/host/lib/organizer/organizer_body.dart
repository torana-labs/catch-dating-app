import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_host_app/today/host_todos.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_insights/parts/host_attention_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The Organizer tab: what the page still needs, the last thirty days, then
/// the page's notes, money, the team and its tools, and the person's own settings. A row shows
/// only when the signed-in person can use it, and says in its own words how
/// things stand. A row whose page has something to do says that instead, in
/// the words and from the list Today uses.
class OrganizerBody extends StatelessWidget {
  const OrganizerBody({
    super.key,
    required this.state,
    this.todos = const HostTodos(),
    required this.onAction,
  });

  final OrganizerState state;
  final HostTodos todos;
  final ValueChanged<OrganizerAction> onAction;

  @override
  Widget build(BuildContext context) {
    final state = this.state;
    final notices = [
      if (!state.isOwner && !state.accessPending && state.can.isEmpty)
        OrganizerNothingOnNotice(state: state)
      else if (todos.has(HostAttentionKind.organizerPage))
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
        ? OrganizerMoneySection(state: state, todos: todos, onAction: onAction)
        : null;
    final team = OrganizerTeamSection(
      state: state,
      todos: todos,
      onAction: onAction,
    );
    final you = OrganizerYouSection(state: state, onAction: onAction);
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

/// The page guests can't see yet, and what it needs next. It is the optional
/// page step Today offers, so hiding that hides this too.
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
    return CatchNotice.inline(
      key: const ValueKey<String>('organizer-page-notice'),
      title: state.pageStarted
          ? l10n.hostOrganizerTabPageAlmost
          : l10n.hostOrganizerTabPageStart,
      body: switch (state.pageStep) {
        OrganizerPageStep.words => l10n.hostOrganizerTabPageNextWords,
        OrganizerPageStep.pictures => l10n.hostOrganizerTabPageNextPictures,
        _ => l10n.hostOrganizerTabPageNextShow,
      },
      tone: CatchNoticeTone.neutral,
      actions: [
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
      container: CatchSectionVariant.menu,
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
              CatchNoticeAction(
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

/// One door out of the tab: what it is, how it stands, and a short value. With
/// a [todo] it says what there is to do instead, and ends in its badge.
class OrganizerDoorRow extends StatelessWidget {
  const OrganizerDoorRow({
    super.key,
    required this.id,
    required this.title,
    required this.note,
    required this.onTap,
    this.end = const CatchRowEnd.opens(),
    this.todo,
  });

  final String id;
  final String title;
  final String note;
  final CatchRowEnd end;
  final HostAttentionItem? todo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final todo = this.todo;
    return CatchIndexRow(
      key: ValueKey<String>('organizer-row-$id'),
      title: title,
      subtitle: todo == null ? note : HostAttentionCopy.of(todo, l10n).body,
      end: todo == null
          ? end
          : CatchRowEnd.valueBadge(organizerTodoBadge(l10n, todo)),
      onTap: onTap,
    );
  }
}

/// The badge of a row whose page has [todo]: something that worked and
/// stopped is red, everything else is still to do.
CatchIndexRowBadge organizerTodoBadge(
  AppLocalizations l10n,
  HostAttentionItem todo,
) {
  final late = todo.urgency == HostAttentionUrgency.immediate;
  return switch (todo.kind) {
    HostAttentionKind.paymentConnectionBroken ||
    HostAttentionKind.whatsappConnectionBroken ||
    HostAttentionKind.webAddressBroken => CatchIndexRowBadge(
      label: l10n.hostOrganizerTabFix,
      tone: CatchBadgeTone.danger,
    ),
    HostAttentionKind.billPayment when late => CatchIndexRowBadge(
      label: l10n.hostOrganizerBillOverdue,
      tone: CatchBadgeTone.danger,
    ),
    _ => CatchIndexRowBadge(
      label: l10n.hostOrganizerTabToDo,
      tone: CatchBadgeTone.warning,
    ),
  };
}

/// The end of a row for something connected. While it is being read, or has
/// something to do that the to-do says, the row only opens.
CatchRowEnd _connectionEnd(
  AppLocalizations l10n,
  OrganizerConnection? connection,
) => switch (connection) {
  OrganizerConnection.missing => CatchRowEnd.value(
    l10n.hostOrganizerTabNotSetUp,
  ),
  OrganizerConnection.waiting => CatchRowEnd.value(
    l10n.hostOrganizerTabWaiting,
  ),
  OrganizerConnection.ready => CatchRowEnd.value(
    l10n.hostOrganizerTabConnected,
  ),
  OrganizerConnection.unfinished ||
  OrganizerConnection.broken ||
  null => const CatchRowEnd.opens(),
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

/// Getting paid, sales, memberships and the platform plan, for those who see
/// money. A bill is never given as an amount, only what it is for and when it
/// is due.
class OrganizerMoneySection extends StatelessWidget {
  const OrganizerMoneySection({
    super.key,
    required this.state,
    required this.todos,
    required this.onAction,
  });

  final OrganizerState state;
  final HostTodos todos;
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
            note: switch (state.payments) {
              OrganizerConnection.missing when provider != null =>
                l10n.hostOrganizerTabPaidConnect(provider: provider),
              OrganizerConnection.ready when provider != null =>
                l10n.hostOrganizerTabPaidReady(provider: provider),
              _ => l10n.hostOrganizerTabPaidOther,
            },
            end: _connectionEnd(l10n, state.payments),
            todo: todos.on(HostAttentionDestinationRoute.hostOrganizerPayments),
            onTap: () => onAction(OrganizerAction.payments),
          ),
        if (state.has(OrganizerPermission.sales))
          OrganizerDoorRow(
            id: 'sales',
            title: l10n.hostSalesTitle,
            note: state.nothingSold
                ? l10n.hostOrganizerTabSalesNone
                : l10n.hostOrganizerTabSalesNote,
            todo: todos.on(HostAttentionDestinationRoute.hostOrganizerSales),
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
        if (state.isOwner)
          OrganizerDoorRow(
            id: 'bill',
            title: l10n.hostOrganizerTabBillTitle,
            note: switch (state.trial) {
              HostTrialStatus(
                state: HostTrialState.notStarted || HostTrialState.scheduled,
              ) =>
                l10n.hostOrganizerTabTrialNotStarted,
              HostTrialStatus(state: HostTrialState.active, :final endsAt?) =>
                l10n.hostOrganizerBillTrialEnds(
                  date: DateFormat.MMMd(l10n.localeName).format(endsAt),
                ),
              _ => l10n.hostOrganizerTabBillNote,
            },
            todo: todos.on(HostAttentionDestinationRoute.hostOrganizerBill),
            onTap: () => onAction(OrganizerAction.bill),
          ),
      ],
    );
  }
}

/// The team, WhatsApp and connected agents.
class OrganizerTeamSection extends StatelessWidget {
  const OrganizerTeamSection({
    super.key,
    required this.state,
    required this.todos,
    required this.onAction,
  });

  final OrganizerState state;
  final HostTodos todos;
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
              OrganizerConnection.waiting => l10n.hostOrganizerTabWaitingNote,
              _ => l10n.hostOrganizerTabWhatsappNone,
            },
            end: _connectionEnd(l10n, state.whatsapp),
            todo: todos.on(
              HostAttentionDestinationRoute.hostOrganizerMessaging,
            ),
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
            todo: todos.on(HostAttentionDestinationRoute.hostOrganizerAgents),
            onTap: () => onAction(OrganizerAction.agents),
          ),
        if (state.showsWebAddress)
          OrganizerDoorRow(
            id: 'web-address',
            title: l10n.hostWebAddressTitle,
            note:
                state.webAddress?.address?.hostname ??
                l10n.hostWebAddressRowNote,
            end: _connectionEnd(
              l10n,
              organizerWebAddressConnection(state.webAddress),
            ),
            todo: todos.on(
              HostAttentionDestinationRoute.hostOrganizerWebAddress,
            ),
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
