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
    required this.onBack,
    this.busy = false,
  });

  final HostProgramState state;
  final String functionId;
  final ValueChanged<HostProgramInvitation> onInvitation;
  final VoidCallback onOpenDoor;
  final VoidCallback onCancel;
  final VoidCallback onRetry;

  /// Leaves for the schedule, when the function is gone.
  final VoidCallback onBack;

  /// A change to this function is on its way.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final function = state.function(functionId);
    if (state.status != HostProgramStatus.ready) {
      return HostProgramStateBody(
        status: state.status,
        title: l10n.loadFailedThisFunction,
        error: state.error,
        shape: CatchSkeletonBlock.detail,
        onRetry: onRetry,
      );
    }
    if (function == null) {
      return CatchPageBody.screen(
        child: CatchEmptyState.because(
          CatchEmptyReason.gone(
            title: l10n.emptyAFunctionGoneTitle,
            back: CatchEmptyAction(
              key: const ValueKey<String>('host-programme-function-back'),
              label: l10n.emptyAFunctionGoneAction,
              onPressed: onBack,
            ),
          ),
          icon: CatchIcons.eventUnavailable,
        ),
      );
    }
    final replies = state.guests == null ? null : state.replies(function);
    final cancelled = function.status == ProgramFunctionStatus.cancelled;
    final invitation = function.isSelectedGuests
        ? HostProgramInvitation.handPicked
        : HostProgramInvitation.everyone;
    final dressCode = function.dressCode;
    final where = [
      ?function.venuePin?.address,
      if (function.instructions case final note? when note.isNotEmpty) note,
    ].join('\n');
    return CatchPageBody.screen(
      children: [
        _HostProgramFunctionSpotlight(
          brandColor:
              (state.program?.branding ?? ProgramBranding.standard).color,
          function: function,
          replies: replies,
        ),
        // Who is coming is part of the page, so a list that would not load
        // says so.
        if (replies == null && state.error != null)
          CatchSection.failed(
            key: const ValueKey<String>('host-programme-guests-failed'),
            message: l10n.loadFailedTheGuestList,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          ),
        if (replies != null && replies.invited > 0)
          CatchMeter(
            variant: CatchMeterVariant.stack,
            value: replies.coming,
            max: replies.invited,
            label: l10n.hostProgramFunctionMeter(name: function.name),
            showLabel: true,
            parts: [
              CatchMeterPart(
                label: l10n.hostProgramFunctionComing,
                value: replies.coming,
              ),
              CatchMeterPart(
                label: l10n.hostProgramFunctionMaybe,
                value: replies.maybe,
                color: CatchMeterPartColor.games,
              ),
              CatchMeterPart(
                label: l10n.hostProgramFunctionNoReply,
                value: replies.noReply,
                color: CatchMeterPartColor.muted,
              ),
            ],
          ),
        CatchSection(
          title: l10n.hostProgramFunctionInvitedTitle,
          note: l10n.hostProgramFunctionInvitedNote,
          dividers: CatchSectionPlacement.none,
          children: [
            // Separate cards stand apart.
            CatchStack(
              gap: CatchStackGap.g8,
              children: [
                for (final option in HostProgramInvitation.values)
                  CatchChoiceTile(
                    key: ValueKey<String>(
                      'host-programme-invitation-${option.name}',
                    ),
                    variant: CatchChoiceTileVariant.row,
                    contractExemption: 'Function invitation mode.',
                    title: switch (option) {
                      HostProgramInvitation.everyone =>
                        l10n.hostProgramFunctionEveryone,
                      HostProgramInvitation.handPicked =>
                        l10n.hostProgramFunctionHandPicked,
                    },
                    subtitle: switch (option) {
                      HostProgramInvitation.everyone =>
                        l10n.hostProgramFunctionEveryoneBody,
                      HostProgramInvitation.handPicked =>
                        l10n.hostProgramFunctionHandPickedBody,
                    },
                    selected: invitation == option,
                    // Picking by hand keeps the guests invited now, which
                    // takes the list to know.
                    onTap:
                        busy ||
                            cancelled ||
                            (replies == null &&
                                option == HostProgramInvitation.handPicked)
                        ? null
                        : () {
                            if (invitation != option) onInvitation(option);
                          },
                  ),
              ],
            ),
          ],
        ),
        if (dressCode != null && dressCode.isNotEmpty)
          CatchSection(
            title: l10n.hostProgramFunctionWearTitle,
            children: [
              CatchIndexRow(
                title: dressCode,
                icon: CatchIcons.person,
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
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
            CatchIndexRow(
              title: l10n.hostProgramFunctionCheckIn,
              icon: CatchIcons.checkIn,
              end: CatchRowEnd.value(
                function.checkInEnabled
                    ? l10n.hostProgramOn
                    : l10n.hostProgramOff,
              ),
              subtitle: function.checkedInCount == null
                  ? null
                  : l10n.hostProgramFunctionCheckedIn(
                      count: function.checkedInCount!,
                    ),
              onTap: null,
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramFunctionWhereTitle,
          children: [
            CatchIndexRow(
              title: function.venueName,
              subtitle: where.isEmpty ? null : where,
              icon: CatchIcons.location,
              onTap: null,
              end: const CatchRowEnd.none(),
            ),
          ],
        ),
        if (!cancelled)
          CatchButton(
            key: const ValueKey<String>('host-programme-function-cancel'),
            label: l10n.hostProgramFunctionCancel(name: function.name),
            variant: CatchButtonVariant.danger,
            fullWidth: true,
            onPressed: busy ? null : onCancel,
          ),
      ],
    );
  }
}

class _HostProgramFunctionSpotlight extends StatelessWidget {
  const _HostProgramFunctionSpotlight({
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
            l10n.hostProgramFunctionWhen(
              day: AppTimeFormatters.weekdayDayMonth(function.startsAt),
              from: AppTimeFormatters.time(function.startsAt),
              to: AppTimeFormatters.time(function.endsAt),
            ),
            variant: CatchTextVariant.labelKicker,
          ),
          CatchText(function.name, variant: CatchTextVariant.displayLg),
          CatchText(function.venueName, variant: CatchTextVariant.bodySmall),
          if (replies != null)
            CatchStack(
              direction: CatchStackDirection.row,
              equal: true,
              children: [
                CatchMetricTile.stat(
                  label: l10n.hostProgramFunctionComing,
                  value: '${replies.coming}',
                  mode: CatchMetricTileMode.tinted,
                ),
                CatchMetricTile.stat(
                  label: l10n.hostProgramFunctionMaybe,
                  value: '${replies.maybe}',
                  mode: CatchMetricTileMode.tinted,
                ),
                CatchMetricTile.stat(
                  label: l10n.hostProgramFunctionNoReply,
                  value: '${replies.noReply}',
                  mode: CatchMetricTileMode.tinted,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
