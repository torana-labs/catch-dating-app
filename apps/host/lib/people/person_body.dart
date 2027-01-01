import 'dart:async';

import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_host_app/people/parts/people_call_row.dart';
import 'package:catch_host_app/people/parts/people_night_row.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/widgets/person_history_section.dart';
import 'package:catch_host_app/people/widgets/person_notes_section.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// One person. On a phone, stacked: who they are with Message, their stats,
/// Notes and tags, their messages, the calls logged with them, what they
/// answered about WhatsApp, where they came from and their events. As the
/// detail pane beside the People list: the pane header with Message, who they
/// are, the stats, then their events and the rest in the phone's order.
/// Records merged into the person follow, each with Undo merge.
class HostPersonBody extends StatelessWidget {
  const HostPersonBody({
    super.key,
    required this.state,
    required this.onMessage,
    required this.onAddTag,
    required this.onRetry,
    required this.onRetryHistory,
    this.pane = false,
    this.attempts = const HostPersonAttempts(),
    this.menu,
    this.onEditTags,
    this.onEditNote,
    this.onUndoMerge,
  });

  final HostPersonState state;
  final VoidCallback onMessage;
  final VoidCallback onAddTag;
  final VoidCallback onRetry;

  /// Reads their messages and where they came from again after a failure.
  final VoidCallback onRetryHistory;

  /// Drawn as the detail pane beside the People list.
  final bool pane;
  final HostPersonAttempts attempts;

  /// The person's other actions, beside Message in the pane header; a phone
  /// has them in its top bar.
  final Widget? menu;

  /// Take tags away; null shows them without Edit tags.
  final VoidCallback? onEditTags;

  /// Change a note; null shows them without Edit note.
  final ValueChanged<HostCustomerNote>? onEditNote;

  /// Undo one merge into the person; null hides the merged records.
  final ValueChanged<HostActiveContactMerge>? onUndoMerge;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final messageStatus = attempts.messaging
        ? CatchButtonStatus.loading
        : CatchButtonStatus.idle;
    final failures = [
      if (attempts.messageError case final error?)
        CatchLocalizedErrorBanner(error, context: AppErrorContext.chat),
      if (attempts.removeError case final error?)
        HostPersonRemoveNotice(error: error),
    ];
    return CatchDataBody<HostPersonState>(
      data: switch (state.status) {
        HostPersonStatus.loading => const CatchData.loading(),
        HostPersonStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostPeoplePersonErrorTitle,
            message: l10n.hostPeoplePersonErrorBody,
            retryLabel: l10n.hostPeopleRetry,
            onRetry: onRetry,
          ),
        ),
        HostPersonStatus.ready => CatchData.ready(state),
      },
      sample: hostPersonSample,
      sectionsBuilder: (state) {
        final history = state.history;
        final events = CatchSection(
          title: l10n.hostPeopleNightsTitle,
          empty: l10n.hostPeopleNightsEmpty,
          children: [
            for (final night in state.nightsWithYou)
              PeopleNightRow(
                key: ValueKey<String>('host-person-night-${night.eventId}'),
                night: night,
              ),
          ],
        );
        return [
          if (pane) ...[
            CatchStack(
              children: [
                CatchPaneHeader(
                  title: state.name,
                  kicker: l10n.hostPeopleTitle,
                  button: CatchTopBarAction(
                    label: l10n.hostPeopleMessage,
                    status: messageStatus,
                    onPressed: onMessage,
                  ),
                  actions: [?menu],
                ),
                ...failures,
              ],
            ),
            CatchStack(
              direction: CatchStackDirection.row,
              align: CatchStackAlign.center,
              children: [
                CatchAvatar.system(size: CatchAvatarSize.xl, name: state.name),
                Expanded(
                  child: HostPersonIdentity(
                    state: state,
                    variant: CatchTextVariant.displaySection,
                  ),
                ),
              ],
            ),
          ] else
            CatchStack(
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CatchAvatar.system(
                    size: CatchAvatarSize.xxl,
                    name: state.name,
                  ),
                ),
                HostPersonIdentity(state: state),
                CatchButton(
                  label: l10n.hostPeopleMessage,
                  leading: CatchIcon(CatchIcons.chat, size: CatchIconSize.md),
                  fullWidth: true,
                  status: messageStatus,
                  onPressed: onMessage,
                ),
                ...failures,
              ],
            ),
          _HostPersonStats(state: state),
          if (pane) events,
          HostPersonNotesSection(
            state: state,
            onAddTag: onAddTag,
            onEditTags: onEditTags,
            onEditNote: onEditNote,
          ),
          HostPersonMessagesSection(history: history, onRetry: onRetryHistory),
          if (state.calls.isNotEmpty || state.callsFailed)
            CatchSection(
              title: l10n.hostPeopleCallsTitle,
              empty: l10n.hostPeopleCallsFailed,
              children: [
                for (final call in state.calls)
                  PeopleCallRow(
                    key: ValueKey<String>(
                      'host-person-call-${call.outreachId}',
                    ),
                    call: call,
                  ),
              ],
            ),
          if (state.whatsappPermission case final permission?)
            HostPersonWhatsappSection(
              permission: permission,
              paused: state.detail?.whatsappAdminSuppressed ?? false,
            ),
          if (history.status == HostPersonHistoryStatus.ready)
            HostPersonOriginsSection(origins: history.origins),
          if (!pane) events,
          if (onUndoMerge case final undo? when state.merges.isNotEmpty)
            CatchSection(
              title: l10n.hostPeopleMergedTitle,
              children: [
                for (final merge in state.merges) ...[
                  if (attempts.undoErrors[merge.mergeReceiptId]
                      case final error?)
                    CatchLocalizedErrorBanner(
                      error,
                      context: AppErrorContext.organizer,
                    ),
                  CatchFactRow(
                    key: ValueKey<String>(
                      'host-person-merge-${merge.mergeReceiptId}',
                    ),
                    label: merge.sourceDisplayName,
                    value: l10n.hostPeopleMergedOn(
                      date: AppTimeFormatters.weekdayDayMonth(merge.mergedAt),
                    ),
                    action: CatchRowEndAction(
                      label: l10n.hostPeopleUndoMerge,
                      busy: attempts.undoing.contains(merge.mergeReceiptId),
                      onPressed: () => undo(merge),
                    ),
                  ),
                ],
              ],
            ),
        ];
      },
    );
  }
}

/// Why the person was not removed. The menu it was picked from stays in view
/// while the page scrolls, so the page comes back up to this.
class HostPersonRemoveNotice extends StatefulWidget {
  const HostPersonRemoveNotice({super.key, required this.error});

  final Object error;

  @override
  State<HostPersonRemoveNotice> createState() => _HostPersonRemoveNoticeState();
}

class _HostPersonRemoveNoticeState extends State<HostPersonRemoveNotice> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(Scrollable.ensureVisible(context, alignment: 0.5));
      }
    });
  }

  @override
  Widget build(BuildContext context) => CatchLocalizedErrorBanner(
    widget.error,
    context: AppErrorContext.organizer,
  );
}

/// A person's name, and since when they come.
class HostPersonIdentity extends StatelessWidget {
  const HostPersonIdentity({
    super.key,
    required this.state,
    this.variant = CatchTextVariant.pageTitle,
  });

  final HostPersonState state;
  final CatchTextVariant variant;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CatchText(state.name, variant: variant, fitWords: true),
      CatchText(
        hostPersonLine(context.l10n, state),
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.secondary,
      ),
    ],
  );
}

/// "Coming since March", or that they have no nights yet.
String hostPersonLine(AppLocalizations l10n, HostPersonState state) {
  final since = state.since;
  if (since == null) return l10n.hostPeoplePersonNoNights;
  return l10n.hostPeoplePersonSince(month: AppTimeFormatters.longMonth(since));
}

/// Nights, Spent and Missed in one row.
class _HostPersonStats extends StatelessWidget {
  const _HostPersonStats({required this.state});

  final HostPersonState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final numbers = NumberFormat.decimalPattern(locale);
    final since = state.since;
    final spent = state.spent;
    final tiles = [
      CatchMetricTile.stat(
        label: l10n.hostPeopleStatNights,
        value: numbers.format(state.nights),
        note: since == null
            ? null
            : l10n.hostPeopleStatNightsSince(
                month: AppTimeFormatters.longMonth(since),
              ),
      ),
      if (spent != null)
        CatchMetricTile.stat(
          label: l10n.hostPeopleStatSpent,
          value: NumberFormat.simpleCurrency(
            locale: moneyFormatLocale(locale, spent.currency),
            name: spent.currency,
            decimalDigits:
                spent.amountMinor %
                        currencyDefinitionForCode(
                          spent.currency,
                        ).minorUnitFactor ==
                    0
                ? 0
                : null,
          ).format(currencyMajorUnits(spent.amountMinor, spent.currency)),
          note: l10n.hostPeopleStatSpentNote,
        ),
      CatchMetricTile.stat(
        label: l10n.hostPeopleStatMissed,
        value: numbers.format(state.missed),
      ),
    ];
    return CatchMetricSection(children: tiles);
  }
}
