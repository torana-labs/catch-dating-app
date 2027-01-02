import 'package:catch_host_app/programs/planner/parts/program_reply_line.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_kernel/phone_display.dart';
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
    this.linkError,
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

  /// Why the link was not sent.
  final String? linkError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ready = state.guestsStatus == HostProgramStatus.ready;
    return CatchDataBody<HostProgramState>(
      data: hostProgramData(
        l10n,
        status: state.guestsStatus,
        value: state,
        onRetry: onRetry,
        empty: ready && state.household(householdId) == null
            ? CatchEmptyState(
                icon: CatchIcons.noResults,
                title: l10n.hostProgramHouseholdMissing,
              )
            : null,
      ),
      sample: HostProgramState.sample,
      sectionsBuilder: (state) {
        final household =
            state.household(householdId) ?? state.households.first;
        final functions = state.functions;
        final contact = household.contact;
        return [
          CatchText(
            [
              ...household.groups,
              l10n.hostProgramGuestCount(count: household.members.length),
              household.replied
                  ? l10n.hostProgramHouseholdReplied
                  : l10n.hostProgramHouseholdWaiting,
            ].join(' · '),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          if (contact != null)
            CatchPersonRow(
              key: const ValueKey<String>('host-programme-household-contact'),
              name: contact.displayName,
              support: phoneForReading(contact.phoneE164!),
              action: CatchRowEndAction(
                label: l10n.hostProgramCall,
                onPressed: () => onCall(contact.phoneE164!),
              ),
            ),
          CatchSection(
            title: l10n.hostProgramGuestsGridTitle,
            children: [
              for (final member in household.members)
                CatchPersonRow(
                  key: ValueKey<String>(
                    'host-programme-member-${member.guestId}',
                  ),
                  name: member.displayName,
                  support: programReplyLine(
                    l10n,
                    names: [for (final function in functions) function.name],
                    all: true,
                    replies: [
                      for (final function in functions)
                        state.reply(member, function),
                    ],
                  ),
                  onTap: switch (onEditMember) {
                    final edit? => () => edit(member),
                    null => null,
                  },
                ),
            ],
          ),
          if (linkError case final error?)
            CatchNotice.inline(tone: CatchNoticeTone.danger, body: error),
          CatchButton(
            key: const ValueKey<String>('host-programme-household-link'),
            label: l10n.hostProgramHouseholdSendLink,
            variant: CatchButtonVariant.secondary,
            leading: CatchIcon(CatchIcons.link),
            fullWidth: true,
            status: sending
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: onSendLink,
          ),
          if (onEdit != null)
            CatchButton(
              key: const ValueKey<String>('host-program-household-edit'),
              label: l10n.hostProgramHouseholdEdit,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: onEdit,
            ),
        ];
      },
    );
  }
}
