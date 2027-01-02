import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Who a function invites.
enum HostProgramInvitation { everyone, handPicked }

/// One function in board order: the spotlight with its replies, the
/// replies meter, who is invited, what to wear, the door, where, and
/// Cancel this function.
class HostProgramFunctionBody extends StatelessWidget {
  const HostProgramFunctionBody({
    super.key,
    required this.state,
    required this.functionId,
    required this.onInvitation,
    required this.onOpenDoor,
    required this.onCancel,
    required this.onRetry,
    this.picked,
    this.canceling = false,
    this.failed,
  });

  final HostProgramState state;
  final String functionId;
  final ValueChanged<HostProgramInvitation> onInvitation;
  final VoidCallback onOpenDoor;
  final VoidCallback onCancel;
  final VoidCallback onRetry;

  /// The invitation just picked, until the page has it; null shows the
  /// function's own.
  final HostProgramInvitation? picked;

  /// Canceling this function is on its way.
  final bool canceling;

  /// Why the last change did not go through: picking an invitation, or
  /// canceling where none is named.
  final ({HostProgramInvitation? picked, String why})? failed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final missing =
        state.status == HostProgramStatus.ready &&
        state.function(functionId) == null;
    return CatchDataBody<HostProgramState>(
      data: hostProgramData(
        l10n,
        status: state.status,
        value: state,
        onRetry: onRetry,
        errorTitle: l10n.hostProgramErrorTitle,
        empty: missing
            ? CatchEmptyState(
                icon: CatchIcons.noResults,
                title: l10n.hostProgramFunctionMissing,
              )
            : null,
      ),
      sample: HostProgramState.sample,
      sectionsBuilder: (state) {
        final function =
            state.function(functionId) ?? HostProgramState.sample.functions[0];
        final cancelled = function.status == ProgramFunctionStatus.cancelled;
        final invitation =
            picked ??
            (function.isSelectedGuests
                ? HostProgramInvitation.handPicked
                : HostProgramInvitation.everyone);
        final checkedIn = function.checkedInCount ?? 0;
        return [
          HostProgramFunctionSpotlightHeader(
            brandColor:
                (state.program?.branding ?? ProgramBranding.standard).color,
            function: function,
            replies: state.guests == null ? null : state.replies(function),
          ),
          CatchSection(
            title: l10n.hostProgramFunctionInvitedTitle,
            note: l10n.hostProgramFunctionInvitedNote,
            children: [
              for (final option in HostProgramInvitation.values) ...[
                if (failed case final failed? when failed.picked == option)
                  CatchNotice.inline(
                    tone: CatchNoticeTone.danger,
                    body: failed.why,
                  ),
                CatchChoiceRow(
                  key: ValueKey<String>(
                    'host-programme-invitation-${option.name}',
                  ),
                  title: switch (option) {
                    HostProgramInvitation.everyone =>
                      l10n.hostProgramFunctionEveryone,
                    HostProgramInvitation.handPicked =>
                      l10n.hostProgramFunctionHandPicked,
                  },
                  support: switch (option) {
                    HostProgramInvitation.everyone =>
                      l10n.hostProgramFunctionEveryoneBody,
                    HostProgramInvitation.handPicked =>
                      l10n.hostProgramFunctionHandPickedBody,
                  },
                  selected: invitation == option,
                  // Hand-picked keeps who is invited now, so it waits for the
                  // guests.
                  onTap:
                      cancelled ||
                          option == HostProgramInvitation.handPicked &&
                              state.guests == null
                      ? null
                      : () {
                          if (invitation != option) onInvitation(option);
                        },
                ),
              ],
            ],
          ),
          CatchSection(
            title: l10n.hostProgramFunctionNightTitle,
            action: cancelled
                ? null
                : CatchSectionAction.opens(
                    label: l10n.hostProgramFunctionOpenDoor,
                    onPressed: onOpenDoor,
                  ),
            children: [
              CatchFactRow(
                label: l10n.hostProgramFunctionCheckIn,
                value: checkedIn > 0
                    ? l10n.hostProgramFunctionCheckedIn(count: checkedIn)
                    : function.checkInEnabled
                    ? l10n.hostProgramOn
                    : l10n.hostProgramOff,
              ),
              if (function.dressCode case final wear? when wear.isNotEmpty)
                CatchFactRow(
                  label: l10n.hostProgramFunctionWearTitle,
                  value: wear,
                ),
              // The hall itself is in the card above.
              if (function.venuePin?.address case final address?
                  when address.trim().isNotEmpty)
                CatchFactRow(label: l10n.hostProgramSetupWhere, value: address),
              if (function.instructions case final note? when note.isNotEmpty)
                CatchFactRow(
                  label: l10n.hostProgramFunctionGuestNote,
                  value: note,
                ),
            ],
          ),
          if (!cancelled)
            CatchSection(
              children: [
                if (failed case final failed? when failed.picked == null)
                  CatchNotice.inline(
                    tone: CatchNoticeTone.danger,
                    body: failed.why,
                  ),
                CatchLinkRow(
                  key: const ValueKey<String>('host-programme-function-cancel'),
                  title: l10n.hostProgramFunctionCancel(name: function.name),
                  destructive: true,
                  busy: canceling,
                  onTap: onCancel,
                ),
              ],
            ),
        ];
      },
    );
  }
}

/// A function in its program's color: when it is, where, and who answered.
/// Its name is in the bar above; a count that is zero is left out.
class HostProgramFunctionSpotlightHeader extends StatelessWidget {
  const HostProgramFunctionSpotlightHeader({
    super.key,
    required this.brandColor,
    required this.function,
    required this.replies,
  });

  final ProgramBrandColor brandColor;
  final OrganizerFunctionDetail function;
  final HostProgramFunctionReplies? replies;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final replies = this.replies;
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: programBrandSurface(brandColor),
      child: CatchStack(
        children: [
          CatchText(
            '${AppTimeFormatters.weekdayDayMonth(function.startsAt)} · ${AppTimeFormatters.timeSpan(function.startsAt, function.endsAt)}',
            variant: CatchTextVariant.displayTitle,
          ),
          CatchText(function.venueName, variant: CatchTextVariant.bodySmall),
          if (replies != null &&
              replies.coming + replies.maybe + replies.noReply > 0)
            CatchMetricSection(
              children: [
                for (final (label, count, note) in [
                  (
                    l10n.hostProgramFunctionComing,
                    replies.coming,
                    replies.people > replies.coming
                        ? l10n.hostProgramFunctionPeople(count: replies.people)
                        : null,
                  ),
                  (l10n.hostProgramCellMaybe, replies.maybe, null),
                  (l10n.hostProgramKeyNoReply, replies.noReply, null),
                ])
                  if (count > 0)
                    CatchMetricTile.stat(
                      label: label,
                      value: '$count',
                      note: note,
                    ),
              ],
            ),
        ],
      ),
    );
  }
}
