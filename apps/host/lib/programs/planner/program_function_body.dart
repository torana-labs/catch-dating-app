import 'package:catch_host_app/programs/planner/program_state.dart';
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
    this.busy = false,
  });

  final HostProgramState state;
  final String functionId;
  final ValueChanged<HostProgramInvitation> onInvitation;
  final VoidCallback onOpenDoor;
  final VoidCallback onCancel;
  final VoidCallback onRetry;

  /// A change to this function is on its way.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final missing =
        state.status == HostProgramStatus.ready &&
        state.function(functionId) == null;
    return CatchDataBody<HostProgramState>(
      data: switch (state.status) {
        _ when missing => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.eventUnavailable,
            title: l10n.hostProgramFunctionMissing,
          ),
        ),
        HostProgramStatus.ready => CatchData.ready(state),
        HostProgramStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostProgramErrorTitle,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: onRetry,
          ),
        ),
        _ => const CatchData.loading(),
      },
      sample: HostProgramState.sample,
      sectionsBuilder: (state) {
        final function =
            state.function(functionId) ?? HostProgramState.sample.functions[0];
        final cancelled = function.status == ProgramFunctionStatus.cancelled;
        final invitation = function.isSelectedGuests
            ? HostProgramInvitation.handPicked
            : HostProgramInvitation.everyone;
        final where = [
          ?function.venuePin?.address,
          if (function.instructions case final note? when note.isNotEmpty) note,
        ].join('\n');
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
                      onTap: cancelled
                          ? null
                          : () {
                              if (!busy && invitation != option) {
                                onInvitation(option);
                              }
                            },
                    ),
                ],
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
              CatchFactRow(
                label: l10n.hostProgramFunctionCheckIn,
                value: !function.checkInEnabled
                    ? l10n.hostProgramOff
                    : checkedIn > 0
                    ? l10n.hostProgramFunctionCheckedIn(count: checkedIn)
                    : l10n.hostProgramOn,
              ),
              if (function.dressCode case final wear? when wear.isNotEmpty)
                CatchFactRow(
                  label: l10n.hostProgramFunctionWearTitle,
                  value: wear,
                ),
              // The hall itself is in the card above.
              if (where.isNotEmpty)
                CatchFactRow(
                  label: l10n.hostProgramFunctionWhereTitle,
                  value: where,
                ),
            ],
          ),
          if (!cancelled)
            CatchSection(
              children: [
                CatchLinkRow(
                  key: const ValueKey<String>('host-programme-function-cancel'),
                  title: l10n.hostProgramFunctionCancel(name: function.name),
                  destructive: true,
                  busy: busy,
                  onTap: busy ? null : onCancel,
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
            l10n.hostProgramFunctionWhen(
              day: AppTimeFormatters.weekdayDayMonth(function.startsAt),
              from: AppTimeFormatters.time(function.startsAt),
              to: AppTimeFormatters.time(function.endsAt),
            ),
            variant: CatchTextVariant.displayTitle,
          ),
          CatchText(function.venueName, variant: CatchTextVariant.bodySmall),
          if (replies != null &&
              replies.coming + replies.maybe + replies.noReply > 0)
            CatchStack(
              direction: CatchStackDirection.row,
              equal: true,
              children: [
                for (final (label, count) in [
                  (l10n.hostProgramFunctionComing, replies.coming),
                  (l10n.hostProgramFunctionMaybe, replies.maybe),
                  (l10n.hostProgramFunctionNoReply, replies.noReply),
                ])
                  if (count > 0)
                    CatchMetricTile.stat(
                      label: label,
                      value: '$count',
                      mode: CatchMetricTileMode.tinted,
                    ),
              ],
            ),
        ],
      ),
    );
  }
}
