import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_host_app/organizer/connection_card.dart';
import 'package:catch_host_app/organizer/messaging_state.dart';
import 'package:catch_host_app/organizer/messaging_test_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The organizer's own WhatsApp number: one connection card that says who
/// messages come from, where the number stands and what to do next, then a
/// test to the host's own phone and what the number sent lately. Counts only: Meta bills the organizer for these
/// messages, and the app shows no charge.
class OrganizerMessagingBody extends StatelessWidget {
  const OrganizerMessagingBody({
    super.key,
    required this.state,
    required this.onAction,
    required this.onSendTest,
    required this.dialCode,
  });

  final OrganizerMessagingState state;
  final ValueChanged<OrganizerMessagingAction> onAction;

  /// Sends a test to the phone number the host typed.
  final ValueChanged<String> onSendTest;

  /// The organizer's country code, such as +91.
  final String dialCode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stage = state.stage;
    final counts = state.connection?.messageCounts;
    return CatchPageBody.screen(
      children: [
        if (stage == null && state.error != null)
          CatchErrorState(
            title: l10n.hostWhatsappErrorTitle,
            message: l10n.hostPeopleMessagesErrorBody,
            retryLabel: l10n.hostOrganizerRetry,
            onRetry: () => onAction(OrganizerMessagingAction.refresh),
            mode: CatchErrorStateMode.inline,
          )
        else if (stage == null)
          HostConnectionCard.loading(title: l10n.hostWhatsappFromOutmore)
        else
          OrganizerWhatsappCard(stage: stage, state: state, onAction: onAction),
        if (state.failure case (:final error, test: false))
          CatchLocalizedErrorBanner(error, context: AppErrorContext.organizer),
        if (stage != null && state.canSendTest)
          OrganizerMessagingTestSection(
            note: stage == OrganizerMessagingStage.cardNeeded
                ? l10n.hostWhatsappTestAfterCard
                : l10n.hostWhatsappTestSheetBody,
            sendLabel: stage == OrganizerMessagingStage.checking
                ? l10n.hostWhatsappSendAgain
                : l10n.hostWhatsappTestSubmit,
            sending: state.sendingTest,
            dialCode: dialCode,
            onSend: (phone) {
              if (!state.busy) onSendTest(phone);
            },
          ),
        if (state.failure case (:final error, test: true))
          CatchLocalizedErrorBanner(error, context: AppErrorContext.organizer),
        if (counts != null && counts.sent > 0)
          OrganizerMessageCountsTile(counts),
      ],
    );
  }
}

/// The WhatsApp connection in the card every connection uses.
class OrganizerWhatsappCard extends StatelessWidget {
  const OrganizerWhatsappCard({
    super.key,
    required this.stage,
    required this.state,
    required this.onAction,
  });

  final OrganizerMessagingStage stage;
  final OrganizerMessagingState state;
  final ValueChanged<OrganizerMessagingAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final connection = state.connection;
    HostConnectionCommand command(
      OrganizerMessagingAction action,
      String label, {
      bool opensBrowser = false,
    }) => HostConnectionCommand(
      id: 'organizer-messaging-${action.name}',
      label: label,
      opensBrowser: opensBrowser,
      running: state.running == action,
      onPressed: () {
        if (!state.busy) onAction(action);
      },
    );
    final disconnect = command(
      OrganizerMessagingAction.disconnect,
      l10n.hostOrganizerPaymentAccountDisconnect,
    );
    final testWarnings = [
      if (connection?.testStatus == 'failed')
        connection?.testFailure == 'paymentNeeded'
            ? l10n.hostWhatsappTestNeedsCard
            : l10n.hostWhatsappTestFailed,
    ];
    return switch (stage) {
      OrganizerMessagingStage.unavailable => HostConnectionCard(
        title: l10n.hostWhatsappFromOutmore,
        status: HostConnectionStatus.notConnected,
        statusLabel: l10n.hostOrganizerPaymentAccountNotConnected,
        lines: [l10n.hostWhatsappUnavailableBody],
      ),
      OrganizerMessagingStage.notConnected => HostConnectionCard(
        title: l10n.hostWhatsappFromOutmore,
        status: HostConnectionStatus.notConnected,
        statusLabel: l10n.hostOrganizerPaymentAccountNotConnected,
        lines: [
          l10n.hostWhatsappNotConnectedBody,
          l10n.hostWhatsappConnectBody,
          l10n.hostWhatsappConnectAppNumberBody,
          if (!state.embeddedSignupSupported)
            l10n.hostWhatsappConnectBrowserBody,
        ],
        command: command(
          OrganizerMessagingAction.connect,
          l10n.hostWhatsappConnect,
          opensBrowser: true,
        ),
      ),
      OrganizerMessagingStage.connecting => HostConnectionCard(
        title: connection == null
            ? l10n.hostWhatsappFromOutmore
            : l10n.hostWhatsappFromYou,
        status: HostConnectionStatus.checking,
        statusLabel: l10n.hostWhatsappChecking,
        lines: [l10n.hostWhatsappConnectingBody],
      ),
      OrganizerMessagingStage.cardNeeded => HostConnectionCard(
        title: l10n.hostWhatsappFromYou,
        status: HostConnectionStatus.stepLeft,
        statusLabel: l10n.hostWhatsappOneStepLeft,
        accountName: connection?.verifiedName,
        accountDetail: connection?.displayPhoneNumber,
        lines: [l10n.hostWhatsappCardBody],
        warnings: testWarnings,
        command: command(
          OrganizerMessagingAction.openManager,
          l10n.hostWhatsappAddCard,
          opensBrowser: true,
        ),
        quietCommands: [disconnect],
      ),
      OrganizerMessagingStage.approvalWaiting => HostConnectionCard(
        title: l10n.hostWhatsappFromYou,
        status: HostConnectionStatus.checking,
        statusLabel: l10n.hostWhatsappApprovalWaiting,
        accountName: connection?.verifiedName,
        accountDetail: connection?.displayPhoneNumber,
        lines: [l10n.hostWhatsappApprovalWaitingBody],
        command: command(
          OrganizerMessagingAction.openManager,
          l10n.hostWhatsappAddCard,
          opensBrowser: true,
        ),
        quietCommands: [
          command(
            OrganizerMessagingAction.refresh,
            l10n.hostOrganizerPaymentAccountRefresh,
          ),
          disconnect,
        ],
      ),
      OrganizerMessagingStage.messageNeeded => HostConnectionCard(
        title: l10n.hostWhatsappFromYou,
        status: HostConnectionStatus.stepLeft,
        statusLabel: l10n.hostWhatsappOneStepLeft,
        accountName: connection?.verifiedName,
        accountDetail: connection?.displayPhoneNumber,
        lines: [l10n.hostWhatsappMessageNeededBody],
        command: command(
          OrganizerMessagingAction.openManager,
          l10n.hostWhatsappOpenManager,
          opensBrowser: true,
        ),
        quietCommands: [
          command(
            OrganizerMessagingAction.refresh,
            l10n.hostOrganizerPaymentAccountRefresh,
          ),
          disconnect,
        ],
      ),
      OrganizerMessagingStage.checking => HostConnectionCard(
        title: l10n.hostWhatsappFromYou,
        status: HostConnectionStatus.checking,
        statusLabel: l10n.hostWhatsappChecking,
        accountName: connection?.verifiedName,
        accountDetail: connection?.displayPhoneNumber,
        lines: [l10n.hostWhatsappCheckingBody],
        quietCommands: [disconnect],
      ),
      OrganizerMessagingStage.connected => HostConnectionCard(
        title: l10n.hostWhatsappFromYou,
        status: HostConnectionStatus.connected,
        statusLabel: l10n.hostOrganizerPaymentAccountConnected,
        accountName: connection?.verifiedName,
        accountDetail: connection?.displayPhoneNumber,
        lines: [l10n.hostWhatsappMetaBillsBody],
        warnings: testWarnings,
        quietCommands: [disconnect],
      ),
      OrganizerMessagingStage.needsReconnect => HostConnectionCard(
        title: l10n.hostWhatsappFromYou,
        status: HostConnectionStatus.broken,
        statusLabel: l10n.hostOrganizerPaymentAccountNeedsReconnect,
        accountName: connection?.verifiedName,
        accountDetail: connection?.displayPhoneNumber,
        lines: [l10n.hostWhatsappReconnectBody],
        command: state.canConnect
            ? command(
                OrganizerMessagingAction.connect,
                l10n.hostWhatsappReconnect,
                opensBrowser: true,
              )
            : null,
        quietCommands: [disconnect],
      ),
    };
  }
}

/// What the organizer's own number sent over the last 30 days.
class OrganizerMessageCountsTile extends StatelessWidget {
  const OrganizerMessageCountsTile(this.counts, {super.key});

  final HostWhatsappMessageCounts counts;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final number = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    return CatchSurface(
      key: const ValueKey<String>('organizer-messaging-counts'),
      child: CatchStack(
        children: [
          CatchStack(
            gap: CatchStackGap.none,
            children: [
              CatchText(
                l10n.hostWhatsappCountsTitle,
                variant: CatchTextVariant.titleRow,
              ),
              CatchText(
                l10n.hostWhatsappCountsNote,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              for (final (label, value) in [
                (l10n.hostWhatsappSent, counts.sent),
                (l10n.hostWhatsappDelivered, counts.delivered),
                (l10n.hostWhatsappRead, counts.read),
              ])
                CatchMetricTile.stat(
                  label: label,
                  value: number.format(value),
                  mode: CatchMetricTileMode.plain,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
