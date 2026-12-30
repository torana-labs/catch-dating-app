import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_host_app/people/parts/people_call_row.dart';
import 'package:catch_host_app/people/parts/people_night_row.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/widgets/person_history_section.dart';
import 'package:catch_host_app/people/widgets/person_notes_section.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// One person, in board order. On a phone, stacked: the avatar, their name
/// and line, Message, their stats, Notes and tags, their messages, the calls
/// logged with them, what they answered about WhatsApp, where they came from
/// and their nights. As the detail pane beside the People list: the pane
/// header with Message, the avatar beside the name, the stats in one row,
/// then their nights and the rest in the phone's order. Records merged into
/// the person follow, each with Undo merge.
class HostPersonBody extends StatelessWidget {
  const HostPersonBody({
    super.key,
    required this.state,
    required this.onMessage,
    required this.onAddTag,
    required this.onRetry,
    required this.onRetryHistory,
    required this.onRetryCalls,
    this.pane = false,
    this.messaging = false,
    this.menu,
    this.onEditNote,
    this.onUndoMerge,
    this.undoing = false,
  });

  final HostPersonState state;
  final VoidCallback onMessage;
  final VoidCallback onAddTag;
  final VoidCallback onRetry;

  /// Reads their messages and where they came from again after a failure.
  final VoidCallback onRetryHistory;

  /// Reads the calls logged with them again after a failure.
  final VoidCallback onRetryCalls;

  /// Drawn as the detail pane beside the People list.
  final bool pane;

  /// A conversation is being opened.
  final bool messaging;

  /// The person's other actions, beside Message in the pane header; a phone
  /// has them in its top bar.
  final Widget? menu;

  /// Change a note; null shows them without Edit note.
  final ValueChanged<HostCustomerNote>? onEditNote;

  /// Undo one merge into the person; null hides the merged records.
  final ValueChanged<HostActiveContactMerge>? onUndoMerge;

  /// A merge is being undone.
  final bool undoing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case HostPersonStatus.loading:
        return const CatchSkeleton.page(CatchSkeletonBlock.detail);
      case HostPersonStatus.error:
        return CatchLocalizedErrorState(
          state.error ?? StateError('The person could not be read'),
          title: l10n.hostPeoplePersonErrorTitle,
          context: AppErrorContext.customer,
          onRetry: onRetry,
        );
      case HostPersonStatus.ready:
        break;
    }
    final since = state.since;
    final message = CatchButton(
      label: l10n.hostPeopleMessage,
      leading: CatchIcon(CatchIcons.chat, size: CatchIconSize.md),
      size: pane ? CatchButtonSize.sm : CatchButtonSize.md,
      fullWidth: !pane,
      status: messaging ? CatchButtonStatus.loading : CatchButtonStatus.idle,
      onPressed: messaging ? null : onMessage,
    );
    final stats = _HostPersonStats(state: state, pane: pane);
    final nights = CatchSection(
      title: l10n.hostPeopleNightsTitle,
      whenEmpty: CatchEmptyReason.fillsItself(
        title: l10n.hostPeoplePersonNoNights,
      ),
      children: [
        for (final night in state.nightsWithYou)
          PeopleNightRow(
            key: ValueKey<String>('host-person-night-${night.eventId}'),
            night: night,
          ),
      ],
    );
    final notes = HostPersonNotesSection(
      state: state,
      pane: pane,
      onAddTag: onAddTag,
      onEditNote: onEditNote,
    );
    final calls = switch (CatchFilled.of(state.calls)) {
      final calls? => CatchSection(
        title: l10n.hostPeopleCallsTitle,
        children: [
          for (final call in calls)
            PeopleCallRow(
              key: ValueKey<String>('host-person-call-${call.outreachId}'),
              call: call,
            ),
        ],
      ),
      null when state.callsFailed => CatchSection.failed(
        title: l10n.hostPeopleCallsTitle,
        message: l10n.loadFailedTheirCalls,
        retryLabel: l10n.sharedActionTryAgain,
        onRetry: onRetryCalls,
      ),
      null when state.callsLoading => CatchSection.loading(
        title: l10n.hostPeopleCallsTitle,
      ),
      null => null,
    };
    final history = state.history;
    final messages = HostPersonMessagesSection(
      history: history,
      onRetry: onRetryHistory,
      onMessage: messaging ? null : onMessage,
    );
    final permission = state.whatsappPermission;
    final whatsapp = permission == null
        ? null
        : HostPersonWhatsappSection(
            permission: permission,
            paused: state.detail?.whatsappAdminSuppressed ?? false,
          );
    // With nothing on record there is nothing to say.
    final origins =
        history.status == HostPersonHistoryStatus.ready &&
            history.origins.isEmpty
        ? null
        : HostPersonOriginsSection(history: history, onRetry: onRetryHistory);
    final undo = onUndoMerge;
    final merges = CatchFilled.of(state.merges);
    final merged = undo == null || merges == null
        ? null
        : CatchSection(
            title: l10n.hostPeopleMergedTitle,
            children: [
              for (final merge in merges)
                CatchIndexRow(
                  key: ValueKey<String>(
                    'host-person-merge-${merge.mergeReceiptId}',
                  ),
                  title: merge.sourceDisplayName,
                  subtitle: l10n.hostPeopleMergedOn(
                    date: AppTimeFormatters.weekdayDayMonth(merge.mergedAt),
                  ),
                  density: CatchIndexRowSize.compact,
                  end: CatchRowEnd.action(
                    label: l10n.hostPeopleUndoMerge,
                    onPressed: undoing ? null : () => undo(merge),
                  ),
                  onTap: null,
                ),
            ],
          );
    if (pane) {
      return CatchStack(
        gap: CatchStackGap.g28,
        children: [
          CatchPaneHeader(
            title: state.name,
            kicker: l10n.hostPeopleTitle,
            trailing: menu == null
                ? message
                : CatchStack(
                    direction: CatchStackDirection.row,
                    gap: CatchStackGap.g4,
                    align: CatchStackAlign.center,
                    children: [message, menu!],
                  ),
          ),
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g20,
            align: CatchStackAlign.center,
            children: [
              CatchAvatar.system(size: CatchAvatarSize.xl, name: state.name),
              Expanded(
                child: CatchStack(
                  gap: CatchStackGap.g4,
                  children: [
                    CatchText(
                      state.name,
                      variant: CatchTextVariant.displaySection,
                      fitWords: true,
                    ),
                    if (since != null)
                      CatchText(
                        l10n.hostPeoplePersonSince(
                          month: AppTimeFormatters.longMonth(since),
                        ),
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.secondary,
                      ),
                  ],
                ),
              ),
            ],
          ),
          stats,
          CatchStack(
            gap: CatchStackGap.g32,
            children: [
              nights,
              notes,
              messages,
              ?calls,
              ?whatsapp,
              ?origins,
              ?merged,
            ],
          ),
        ],
      );
    }
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          align: CatchStackAlign.start,
          children: [
            CatchAvatar.system(size: CatchAvatarSize.xxl, name: state.name),
            CatchText(
              state.name,
              variant: CatchTextVariant.pageTitle,
              fitWords: true,
            ),
            if (since != null)
              CatchText(
                l10n.hostPeoplePersonSince(
                  month: AppTimeFormatters.longMonth(since),
                ),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
        message,
        stats,
        notes,
        messages,
        ?calls,
        ?whatsapp,
        ?origins,
        nights,
        ?merged,
      ],
    );
  }
}

/// Nights, Spent and Missed: two to a row on a phone, one row in the pane.
class _HostPersonStats extends StatelessWidget {
  const _HostPersonStats({required this.state, required this.pane});

  final HostPersonState state;
  final bool pane;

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
            decimalDigits: 0,
          ).format(currencyMajorUnits(spent.amountMinor, spent.currency)),
          note: l10n.hostPeopleStatSpentNote,
        ),
      CatchMetricTile.stat(
        label: l10n.hostPeopleStatMissed,
        value: numbers.format(state.missed),
        note: state.missed == 0 && state.nights > 0
            ? l10n.hostPeopleStatMissedNever
            : null,
        noteTone: CatchMetricTileTone.success,
      ),
    ];
    if (pane || tiles.length < 3) {
      return CatchStack(
        direction: CatchStackDirection.row,
        equal: true,
        children: tiles,
      );
    }
    return CatchStack(
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          children: tiles.take(2).toList(),
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          children: tiles.skip(2).toList(),
        ),
      ],
    );
  }
}
