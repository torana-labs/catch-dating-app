import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The rows under Next on Done, in board order.
enum HostSetupNextStep { instagramBio, team, rehearse }

/// Done: the page exists, its link and three next steps.
class HostSetupDoneBody extends StatelessWidget {
  const HostSetupDoneBody({
    super.key,
    required this.name,
    required this.live,
    required this.onNextStep,
    this.link,
    this.onCopy,
    this.copied = false,
  });

  /// The page's name, empty until the page is read.
  final String name;

  /// The public page is published; null until it is read.
  final bool? live;

  /// The public address, once the page has one.
  final String? link;
  final VoidCallback? onCopy;
  final bool copied;
  final ValueChanged<HostSetupNextStep> onNextStep;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final link = this.link;
    return CatchPageBody.sections([
      CatchStack(
        align: CatchStackAlign.start,
        children: [
          CatchBadge(
            label: live ?? false
                ? l10n.hostOnboardingDoneLive
                : l10n.hostOnboardingDoneCreated,
            tone: CatchBadgeTone.success,
            icon: CatchIcons.success,
          ),
          if (name.isNotEmpty)
            CatchText(
              l10n.hostOnboardingDoneTitle(name: name),
              variant: CatchTextVariant.pageTitle,
            ),
        ],
      ),
      CatchSection(
        children: [
          CatchFactRow(
            label: l10n.hostOnboardingPageKicker,
            value:
                link ??
                (live == false ? l10n.hostOnboardingDoneLinkPending : null),
            action: link == null
                ? null
                : CatchRowEndAction(
                    key: const ValueKey<String>('host-setup-copy-link'),
                    label: copied
                        ? l10n.hostOnboardingDoneCopied
                        : l10n.hostOnboardingDoneCopy,
                    onPressed: onCopy,
                  ),
          ),
        ],
      ),
      CatchSection(
        title: l10n.hostOnboardingDoneNextTitle,
        children: [
          for (final step in HostSetupNextStep.values)
            if ((live ?? false) || step != HostSetupNextStep.instagramBio)
              CatchLinkRow(
                key: ValueKey<String>('host-setup-next-${step.name}'),
                title: switch (step) {
                  HostSetupNextStep.instagramBio =>
                    l10n.hostOnboardingDoneNextBio,
                  HostSetupNextStep.team => l10n.hostOnboardingDoneNextTeam,
                  HostSetupNextStep.rehearse =>
                    l10n.hostOnboardingDoneNextRehearse,
                },
                support: switch (step) {
                  HostSetupNextStep.instagramBio =>
                    l10n.hostOnboardingDoneNextBioNote,
                  HostSetupNextStep.team => l10n.hostOnboardingDoneNextTeamNote,
                  HostSetupNextStep.rehearse =>
                    l10n.hostOnboardingDoneNextRehearseNote,
                },
                onTap: () => onNextStep(step),
              ),
        ],
      ),
    ], lane: CatchPageBodySize.reading);
  }
}
