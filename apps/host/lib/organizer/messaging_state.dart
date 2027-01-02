import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:flutter/foundation.dart';

/// What a control on the WhatsApp screen asks for.
enum OrganizerMessagingAction {
  connect,

  /// Open Meta's own pages, where the host adds a payment card or writes a
  /// message for approval.
  openManager,
  disconnect,

  /// Read the connection again.
  refresh,
}

/// Where the organizer's own WhatsApp number stands.
enum OrganizerMessagingStage {
  /// No number, and none can be connected from here.
  unavailable,
  notConnected,

  /// Meta's sign-up window is open.
  connecting,

  /// Connected, but Meta sends nothing until the host adds a payment card. A
  /// test that arrives proves they did.
  cardNeeded,

  /// Connected, and Meta is still deciding on the first message.
  approvalWaiting,

  /// Connected, but Meta has approved no message that a test could use, and
  /// is deciding on none.
  messageNeeded,

  /// A test is on its way.
  checking,
  connected,
  needsReconnect,
}

/// The WhatsApp screen as plain values: the organizer's messaging setup, how
/// this client can connect a number, and the command running.
@immutable
class OrganizerMessagingState {
  const OrganizerMessagingState({
    this.setup,
    this.error,
    this.embeddedSignupSupported = false,
    this.connectsInBrowser = false,
    this.running,
    this.sendingTest = false,
    this.failure,
    this.testError,
    this.dialCode = '',
  });

  /// Null while it is first read, or after the read failed.
  final HostMessagingSetup? setup;
  final Object? error;

  /// Meta's sign-up runs here (the web Host app).
  final bool embeddedSignupSupported;

  /// Connect opens the web Host app in the browser (the phone apps).
  final bool connectsInBrowser;

  /// The command running; null when none is.
  final OrganizerMessagingAction? running;

  /// A test is being sent.
  final bool sendingTest;

  /// Why the last command did not go through.
  final String? failure;

  /// Why the last test was not sent.
  final String? testError;

  /// The organizer's own, which a typed number starts from.
  final String dialCode;

  bool get busy => running != null || sendingTest;

  HostWhatsappConnection? get connection =>
      setup?.connection?.status == 'disconnected' ? null : setup?.connection;

  bool get canConnect =>
      (setup?.providerConfigured ?? false) &&
      (embeddedSignupSupported || connectsInBrowser);

  /// Null until the setup is read.
  OrganizerMessagingStage? get stage {
    if (setup == null) return null;
    if (embeddedSignupSupported &&
        running == OrganizerMessagingAction.connect) {
      return OrganizerMessagingStage.connecting;
    }
    final connection = this.connection;
    if (connection == null) {
      return canConnect
          ? OrganizerMessagingStage.notConnected
          : OrganizerMessagingStage.unavailable;
    }
    return switch (connection.status) {
      'active' => OrganizerMessagingStage.connected,
      'tokenRevoked' || 'blocked' => OrganizerMessagingStage.needsReconnect,
      _ when connection.testStatus == 'pending' =>
        OrganizerMessagingStage.checking,
      _ when testTemplate == null =>
        _messageWaiting
            ? OrganizerMessagingStage.approvalWaiting
            : OrganizerMessagingStage.messageNeeded,
      _ => OrganizerMessagingStage.cardNeeded,
    };
  }

  /// The approved message a test sends: one that needs no picture, with the
  /// fewest blanks to fill. The host never picks it.
  HostWhatsappTemplate? get testTemplate {
    HostWhatsappTemplate? best;
    for (final template
        in setup?.approvedTemplates ?? const <HostWhatsappTemplate>[]) {
      if (template.hasMediaHeader) continue;
      if (best == null ||
          template.variableNames.length < best.variableNames.length) {
        best = template;
      }
    }
    return best;
  }

  /// Whether a message a test could use still waits for Meta's answer.
  bool get _messageWaiting =>
      setup?.templates.any(
        (template) => template.status == 'PENDING' && !template.hasMediaHeader,
      ) ??
      false;

  bool get canSendTest =>
      (setup?.providerConfigured ?? false) &&
      connection != null &&
      testTemplate != null;
}
