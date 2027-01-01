part of 'host_operational_roster_section.dart';

class HostRosterHandoffSheet extends StatelessWidget {
  const HostRosterHandoffSheet({
    super.key,
    required this.instructions,
    required this.onCopy,
  });

  final EventRosterHandoffInstructions instructions;
  final Future<void> Function(String value) onCopy;

  @override
  Widget build(BuildContext context) {
    final emailAlias = instructions.emailAlias;
    final whatsappNumber = instructions.whatsappNumber;
    final whatsappMessage = instructions.whatsappMessage;
    return CatchSheet.sections(
      [
        if (!instructions.hasAvailableChannel)
          CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            body: context.l10n.hostsOperationalRosterForwardProviderSetup,
          ),
        CatchSection(
          children: [
            CatchFactRow(
              label: context.l10n.hostsOperationalRosterForwardEmail,
              value:
                  emailAlias ??
                  context.l10n.hostsOperationalRosterForwardNotAvailable,
              action: emailAlias == null
                  ? null
                  : CatchRowEndAction(
                      label: context.l10n.hostsOperationalRosterForwardCopy,
                      onPressed: () => unawaited(onCopy(emailAlias)),
                    ),
            ),
            CatchFactRow(
              label: context.l10n.hostsOperationalRosterForwardWhatsapp,
              value: whatsappNumber == null || whatsappMessage == null
                  ? context.l10n.hostsOperationalRosterForwardNotAvailable
                  : context.l10n.hostsOperationalRosterForwardWhatsappBody(
                      whatsappNumber: whatsappNumber,
                      whatsappMessage: whatsappMessage,
                    ),
              action: whatsappNumber == null || whatsappMessage == null
                  ? null
                  : CatchRowEndAction(
                      label: context.l10n.hostsOperationalRosterForwardCopy,
                      onPressed: () => unawaited(
                        onCopy('$whatsappNumber\n$whatsappMessage'),
                      ),
                    ),
            ),
          ],
        ),
      ],
      title: context.l10n.hostsOperationalRosterForwardTitle,
      subtitle: context.l10n.hostsOperationalRosterForwardSubtitle,
      secondary: CatchDockAction(
        label: context.l10n.hostsOperationalRosterForwardDone,
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}
