import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where an account the host connects stands. It sets the badge's color; the
/// card's owner words the label.
enum HostConnectionStatus {
  notConnected,
  checking,
  stepLeft,
  connected,
  broken,
}

/// One command on a [HostConnectionCard].
@immutable
class HostConnectionCommand {
  const HostConnectionCommand({
    required this.label,
    required this.onPressed,
    this.id,
    this.opensBrowser = false,
    this.running = false,
  });

  final String label;

  /// Null while the command cannot run.
  final VoidCallback? onPressed;

  /// The button's key, for tests.
  final String? id;

  /// The command leaves the app, so its button carries the open-out arrow.
  final bool opensBrowser;
  final bool running;
}

/// The one card for an account the host connects: a payment
/// provider or their WhatsApp number. It says what the connection does,
/// where it stands, whose account it is, and holds every command for it,
/// Disconnect included.
class HostConnectionCard extends StatelessWidget {
  const HostConnectionCard({
    super.key,
    required this.title,
    required HostConnectionStatus this.status,
    required this.statusLabel,
    this.accountName,
    this.accountDetail,
    this.lines = const <String>[],
    this.warnings = const <String>[],
    this.command,
    this.mainCommand = true,
    this.quietCommands = const <HostConnectionCommand>[],
  });

  /// The card's shape while the connection is first read.
  const HostConnectionCard.loading({super.key, required this.title})
    : status = null,
      statusLabel = '',
      accountName = null,
      accountDetail = null,
      lines = const <String>[],
      warnings = const <String>[],
      command = null,
      mainCommand = true,
      quietCommands = const <HostConnectionCommand>[];

  static const _sampleLine =
      '${CatchSkeleton.sampleDescriptionText} '
      '${CatchSkeleton.sampleSupportingText} '
      '${CatchSkeleton.sampleDescriptionText} '
      '${CatchSkeleton.sampleSupportingText}';

  final String title;

  /// Null while the connection is first read.
  final HostConnectionStatus? status;
  final String statusLabel;

  /// Whose account it is, such as the verified name, and what identifies it,
  /// such as the phone number.
  final String? accountName;
  final String? accountDetail;
  final List<String> lines;

  /// What went wrong, or what the host must know before trusting the
  /// connection, such as test mode.
  final List<String> warnings;
  final HostConnectionCommand? command;

  /// Whether [command] is what this card is waiting for. Once connected it is
  /// only an extra, so it is drawn quieter.
  final bool mainCommand;

  /// The commands drawn as plain words. None of them leaves the app: they
  /// have no room for the arrow that says so.
  final List<HostConnectionCommand> quietCommands;

  @override
  Widget build(BuildContext context) {
    final status = this.status;
    if (status == null) {
      return CatchSkeleton.content(
        child: HostConnectionCard(
          title: title,
          status: HostConnectionStatus.connected,
          statusLabel: CatchSkeleton.sampleDateText,
          lines: const [_sampleLine],
          quietCommands: const [
            HostConnectionCommand(
              label: CatchSkeleton.sampleDateText,
              onPressed: null,
            ),
          ],
        ),
      );
    }
    final command = this.command;
    final accountName = this.accountName;
    final accountDetail = this.accountDetail;
    Key? keyOf(HostConnectionCommand command) => switch (command.id) {
      final id? => ValueKey<String>(id),
      null => null,
    };
    CatchButtonStatus statusOf(HostConnectionCommand command) =>
        command.running ? CatchButtonStatus.loading : CatchButtonStatus.idle;
    return CatchSurface(
      child: CatchStack(
        children: [
          CatchStack(
            direction: CatchStackDirection.row,
            justify: CatchStackJustify.between,
            align: CatchStackAlign.center,
            gap: CatchStackGap.g8,
            wrap: true,
            children: [
              CatchText(title, variant: CatchTextVariant.titleRow),
              CatchBadge(
                label: statusLabel,
                tone: switch (status) {
                  HostConnectionStatus.connected => CatchBadgeTone.success,
                  HostConnectionStatus.stepLeft ||
                  HostConnectionStatus.broken => CatchBadgeTone.warning,
                  HostConnectionStatus.notConnected ||
                  HostConnectionStatus.checking => CatchBadgeTone.neutral,
                },
                dot: true,
              ),
            ],
          ),
          if (accountName != null || accountDetail != null)
            CatchStack(
              gap: CatchStackGap.none,
              children: [
                if (accountName != null) CatchText(accountName),
                if (accountDetail != null)
                  CatchText(
                    accountDetail,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                    numeric: true,
                  ),
              ],
            ),
          for (final line in lines)
            CatchText(line, variant: CatchTextVariant.bodySmall),
          for (final warning in warnings)
            CatchNotice.inline(body: warning, tone: CatchNoticeTone.warning),
          if (command != null || quietCommands.isNotEmpty)
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g16,
              wrap: true,
              children: [
                if (command != null)
                  CatchButton(
                    key: keyOf(command),
                    label: command.label,
                    variant: mainCommand
                        ? CatchButtonVariant.primary
                        : CatchButtonVariant.secondary,
                    size: CatchButtonSize.md,
                    trailing: command.opensBrowser
                        ? CatchIcon(CatchIcons.openExternal)
                        : null,
                    status: statusOf(command),
                    onPressed: command.running ? null : command.onPressed,
                  ),
                for (final quiet in quietCommands)
                  // Without the inset of a filled button, so its words line up
                  // with the card's when it wraps under one.
                  CatchButton.text(
                    key: keyOf(quiet),
                    label: quiet.label,
                    status: statusOf(quiet),
                    padding: EdgeInsets.zero,
                    alignment: AlignmentDirectional.centerStart,
                    onPressed: quiet.running ? null : quiet.onPressed,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
