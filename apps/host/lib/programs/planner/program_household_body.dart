import 'package:catch_host_app/programs/planner/parts/program_household_reply_row.dart';
import 'package:catch_host_app/programs/planner/parts/program_reply_badge.dart';
import 'package:catch_host_app/programs/planner/parts/program_reply_text.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One household in board order: its side, groups, size and whether it
/// has replied, the person to call, each member's answer for each
/// function (tap a member to change them), Send their link again and Edit
/// household.
class HostProgramHouseholdBody extends StatelessWidget {
  const HostProgramHouseholdBody({
    super.key,
    required this.state,
    required this.householdId,
    required this.onCall,
    required this.onSendLink,
    required this.onRetry,
    this.onEditMember,
    this.onEdit,
    this.sending = false,
  });

  final HostProgramState state;
  final String householdId;

  /// Calls a member's phone.
  final ValueChanged<String> onCall;
  final VoidCallback? onSendLink;
  final VoidCallback onRetry;

  /// Opens a member's answers to change them; null when they cannot be
  /// changed (an archived program).
  final ValueChanged<ProgramGuestRow>? onEditMember;

  /// Opens the household to change it; null hides it.
  final VoidCallback? onEdit;

  /// The RSVP link is being made.
  final bool sending;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.guestsStatus != HostProgramStatus.ready) {
      return HostProgramStateBody(status: state.guestsStatus, onRetry: onRetry);
    }
    final household = state.household(householdId);
    if (household == null) {
      return CatchPageBody.screen(
        child: CatchEmptyState(
          icon: CatchIcons.people,
          title: l10n.hostProgramHouseholdMissing,
        ),
      );
    }
    final functions = state.functions;
    final contact = household.contact;
    return CatchPageBody.screen(
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g6,
          wrap: true,
          children: [
            for (final group in household.groups) CatchBadge(label: group),
            CatchBadge(
              label: l10n.hostProgramGuestCount(
                count: household.members.length,
              ),
            ),
            if (household.replied)
              CatchBadge(
                label: l10n.hostProgramHouseholdReplied,
                tone: CatchBadgeTone.success,
                icon: CatchIcons.check,
              )
            else
              CatchBadge(
                label: l10n.hostProgramHouseholdWaiting,
                tone: CatchBadgeTone.warning,
              ),
          ],
        ),
        if (contact != null)
          CatchIndexRow(
            key: const ValueKey<String>('host-programme-household-contact'),
            title: contact.displayName,
            subtitle: contact.phoneE164,
            leading: CatchAvatar.system(
              size: CatchAvatarSize.md,
              name: contact.displayName,
            ),
            end: CatchRowEnd.action(
              label: l10n.hostProgramCall,
              onPressed: () => onCall(contact.phoneE164!),
            ),
            onTap: null,
          ),
        CatchSectionColumnsLayout(
          labels: [for (final f in functions) f.name],
          builder: (context, hasRoom) => CatchSection(
            title: l10n.hostProgramGuestsGridTitle,
            children: [
              if (hasRoom)
                ProgramGridHeader(names: [for (final f in functions) f.name]),
              for (final member in household.members)
                CatchIndexRow(
                  key: ValueKey<String>(
                    'host-programme-member-${member.guestId}',
                  ),
                  title: member.displayName,
                  footer: !hasRoom
                      ? ProgramReplyText(
                          names: [for (final f in functions) f.name],
                          replies: [
                            for (final function in functions)
                              state.reply(member, function),
                          ],
                        )
                      : CatchStack.gridLine(
                          gap: CatchStackGap.g4,
                          children: [
                            for (final function in functions)
                              programReplyBadge(
                                l10n,
                                state.reply(member, function),
                              ),
                          ],
                        ),
                  onTap: switch (onEditMember) {
                    final edit? => () => edit(member),
                    null => null,
                  },
                  end: onEditMember != null
                      ? const CatchRowEnd.opens()
                      : const CatchRowEnd.none(),
                ),
            ],
          ),
        ),
        CatchButton(
          key: const ValueKey<String>('host-programme-household-link'),
          label: l10n.hostProgramHouseholdSendLink,
          variant: CatchButtonVariant.secondary,
          leading: CatchIcon(CatchIcons.send),
          fullWidth: true,
          status: sending ? CatchButtonStatus.loading : CatchButtonStatus.idle,
          onPressed: sending ? null : onSendLink,
        ),
        if (onEdit != null)
          CatchButton(
            key: const ValueKey<String>('host-program-household-edit'),
            label: l10n.hostProgramHouseholdEdit,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: onEdit,
          ),
      ],
    );
  }
}
