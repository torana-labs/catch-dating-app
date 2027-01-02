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

  /// What this card is waiting for.
  final HostConnectionCommand? command;

  /// The commands beside or under it, two at most. The last one, Disconnect,
  /// is words; one before it is outlined.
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
    CatchDockAction actionOf(
      HostConnectionCommand command, {
      bool quiet = false,
    }) => CatchDockAction(
      key: switch (command.id) {
        final id? => ValueKey<String>(id),
        null => null,
      },
      label: command.label,
      emphasis: quiet
          ? CatchDockActionEmphasis.quiet
          : CatchDockActionEmphasis.primary,
      opens: command.opensBrowser,
      loading: command.running,
      onPressed: command.onPressed,
    );
    final quiet = [
      for (final (index, command) in quietCommands.indexed)
        actionOf(command, quiet: index == quietCommands.length - 1),
    ];
    return CatchSurface(
      child: CatchStack(
        children: [
          CatchStack(
            direction: CatchStackDirection.row,
            justify: CatchStackJustify.between,
            align: CatchStackAlign.center,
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
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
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
          // Two quiet ones stand under the one this card is waiting for.
          if (command != null || quiet.length == 1)
            CatchActionRow(
              primary: command == null ? null : actionOf(command),
              secondary: quiet.length == 1 ? quiet.single : null,
            ),
          if (quiet.length > 1) CatchActionRow.equal(quiet),
        ],
      ),
    );
  }
}
