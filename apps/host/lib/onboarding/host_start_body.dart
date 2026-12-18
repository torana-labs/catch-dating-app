import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// "How will you host?": start an organizer of your own, or join the team
/// of one that already runs.
///
/// Joining needs the organizer to add this number, so "Join a team" opens a
/// panel with the number and a share button instead of a request.
class HostStartBody extends StatelessWidget {
  const HostStartBody({
    super.key,
    required this.phoneNumber,
    required this.joinOpen,
    required this.onStartOwn,
    required this.onJoin,
    required this.onShareNumber,
  });

  /// The signed-in number, as the organizer should type it; null when the
  /// account has none to show.
  final String? phoneNumber;

  /// Whether the join panel is open.
  final bool joinOpen;

  final VoidCallback onStartOwn;
  final VoidCallback onJoin;
  final VoidCallback onShareNumber;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final number = phoneNumber;
    return CatchPageBody.screen(
      children: [
        CatchText(l10n.hostStartLead, tone: CatchTextTone.secondary),
        CatchStack(
          children: [
            CatchChoiceTile(
              key: const ValueKey<String>('host-start-own'),
              variant: CatchChoiceTileVariant.row,
              icon: CatchIcons.add,
              title: l10n.hostStartOwnTitle,
              subtitle: l10n.hostStartOwnNote,
              contractExemption: 'A navigation choice; it stores nothing.',
              onTap: onStartOwn,
            ),
            CatchChoiceTile(
              key: const ValueKey<String>('host-start-join'),
              variant: CatchChoiceTileVariant.row,
              icon: CatchIcons.people,
              title: l10n.hostStartJoinTitle,
              subtitle: l10n.hostStartJoinNote,
              selected: joinOpen,
              contractExemption: 'A navigation choice; it stores nothing.',
              onTap: onJoin,
            ),
          ],
        ),
        if (joinOpen)
          CatchSection(
            key: const ValueKey<String>('host-start-join-panel'),
            title: l10n.hostStartJoinAsk,
            dividers: CatchSectionPlacement.none,
            children: [
              if (number != null)
                CatchText(
                  number,
                  key: const ValueKey<String>('host-start-number'),
                  variant: CatchTextVariant.displaySm,
                ),
              CatchText(
                l10n.hostStartJoinWaiting,
                tone: CatchTextTone.secondary,
              ),
              if (number != null)
                CatchButton(
                  key: const ValueKey<String>('host-start-share-number'),
                  label: l10n.hostStartJoinShare,
                  leading: CatchIcon(CatchIcons.share),
                  onPressed: onShareNumber,
                ),
            ],
          ),
      ],
    );
  }
}
