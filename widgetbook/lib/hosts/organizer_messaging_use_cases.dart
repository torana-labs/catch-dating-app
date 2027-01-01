import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_host_app/organizer/connection_card.dart';
import 'package:catch_host_app/organizer/messaging_body.dart';
import 'package:catch_host_app/organizer/messaging_screen.dart';
import 'package:catch_host_app/organizer/messaging_state.dart';
import 'package:catch_host_app/organizer/messaging_test_section.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/hosts/operations/preview.dart';
import 'package:widgetbook_workspace/support/host_preview.dart';
import 'package:widgetbook_workspace/support/page_preview.dart';

import '../preview_layout_contracts.dart';

const _path = '[P1 product surfaces]/Host/Organiser/WhatsApp';

HostWhatsappConnection _connection(
  String status, {
  String testStatus = 'delivered',
  String? testFailure,
}) => HostWhatsappConnection(
  connectionId: 'connection-1',
  status: status,
  displayPhoneNumber: '+91 98765 43210',
  verifiedName: 'Lantern Lane',
  qualityRating: 'GREEN',
  messagingLimitTier: 'TIER_1K',
  templateSyncStatus: 'ready',
  webhookStatus: 'healthy',
  testStatus: testStatus,
  testFailure: testFailure,
  messageCounts: const HostWhatsappMessageCounts(
    sent: 286,
    delivered: 279,
    read: 251,
  ),
  revision: 1,
);

HostMessagingSetup _setup({
  HostWhatsappConnection? connection,
  List<HostWhatsappTemplate> templates = const [],
}) => HostMessagingSetup(
  organizerId: 'preview-organizer',
  providerConfigured: true,
  embeddedSignup: const HostWhatsappEmbeddedSignupConfig(
    appId: 'app-id',
    configId: 'config-id',
    graphVersion: 'v24.0',
  ),
  connection: connection,
  templates: templates,
);

const _template = HostWhatsappTemplate(
  templateId: 'template-1',
  name: 'event_invite',
  language: 'en',
  category: 'MARKETING',
  status: 'APPROVED',
  variableNames: ['name'],
  hasMediaHeader: false,
  buttonKinds: [],
);

const _waiting = HostWhatsappTemplate(
  templateId: 'template-2',
  name: 'guest_payment_receipt',
  language: 'en',
  category: 'UTILITY',
  status: 'PENDING',
  variableNames: ['first_name'],
  hasMediaHeader: false,
  buttonKinds: [],
);

Widget _body(OrganizerMessagingState state) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  height: WidgetbookPreviewLayout.hostEditorViewportHeight,
  child: hostPreview(
    CatchScreen(
      body: OrganizerMessagingBody(
        state: state,
        dialCode: '+91',
        onAction: (_) {},
        onSendTest: (_) {},
      ),
    ),
  ),
);

@widgetbook.UseCase(name: 'Loading', type: OrganizerMessagingBody, path: _path)
Widget messagingLoading(BuildContext context) =>
    _body(const OrganizerMessagingState());

@widgetbook.UseCase(
  name: 'Cannot connect here',
  type: OrganizerMessagingBody,
  path: _path,
)
Widget messagingUnavailable(BuildContext context) =>
    _body(OrganizerMessagingState(setup: _setup()));

@widgetbook.UseCase(
  name: 'Not connected, web',
  type: OrganizerMessagingBody,
  path: _path,
)
Widget messagingNotConnected(BuildContext context) => _body(
  OrganizerMessagingState(setup: _setup(), embeddedSignupSupported: true),
);

@widgetbook.UseCase(
  name: 'Not connected, phone',
  type: OrganizerMessagingBody,
  path: _path,
)
Widget messagingNotConnectedPhone(BuildContext context) =>
    _body(OrganizerMessagingState(setup: _setup(), connectsInBrowser: true));

@widgetbook.UseCase(
  name: 'Connecting',
  type: OrganizerMessagingBody,
  path: _path,
)
Widget messagingConnecting(BuildContext context) => _body(
  OrganizerMessagingState(
    setup: _setup(),
    embeddedSignupSupported: true,
    running: OrganizerMessagingAction.connect,
  ),
);

@widgetbook.UseCase(
  name: 'Card needed',
  type: OrganizerMessagingBody,
  path: _path,
)
Widget messagingCardNeeded(BuildContext context) => _body(
  OrganizerMessagingState(
    setup: _setup(
      connection: _connection(
        'testing',
        testStatus: 'failed',
        testFailure: 'paymentNeeded',
      ),
      templates: const [_template],
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Waiting for Meta',
  type: OrganizerMessagingBody,
  path: _path,
)
Widget messagingApprovalWaiting(BuildContext context) => _body(
  OrganizerMessagingState(
    setup: _setup(
      connection: _connection('testing', testStatus: 'notSent'),
      templates: const [_waiting],
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Message needed',
  type: OrganizerMessagingBody,
  path: _path,
)
Widget messagingMessageNeeded(BuildContext context) => _body(
  OrganizerMessagingState(
    setup: _setup(connection: _connection('testing', testStatus: 'notSent')),
  ),
);

@widgetbook.UseCase(name: 'Checking', type: OrganizerMessagingBody, path: _path)
Widget messagingChecking(BuildContext context) => _body(
  OrganizerMessagingState(
    setup: _setup(
      connection: _connection('testing', testStatus: 'pending'),
      templates: const [_template],
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Connected',
  type: OrganizerMessagingBody,
  path: _path,
)
Widget messagingActive(BuildContext context) => _body(
  OrganizerMessagingState(
    setup: _setup(
      connection: _connection('active'),
      templates: const [_template],
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Needs reconnecting',
  type: OrganizerMessagingBody,
  path: _path,
)
Widget messagingNeedsReconnect(BuildContext context) => _body(
  OrganizerMessagingState(
    setup: _setup(connection: _connection('tokenRevoked')),
    connectsInBrowser: true,
  ),
);

@widgetbook.UseCase(
  name: 'Ask for a phone',
  type: OrganizerMessagingTestSection,
  path: _path,
)
Widget messagingTestSection(BuildContext context) =>
    WidgetbookHostComponentFrame(
      child: OrganizerMessagingTestSection(
        note:
            'We’ll send one WhatsApp message to check that your number works.',
        sendLabel: 'Send test',
        sending: false,
        dialCode: '+91',
        onSend: (_) {},
      ),
    );

@widgetbook.UseCase(
  name: 'Every status',
  type: HostConnectionCard,
  path: '[P1 product surfaces]/Host operations/Sections',
)
Widget hostConnectionCardPreview(BuildContext context) => hostPreview(
  WidgetbookScrollCatalogFrame(
    title: 'One card for every account a host connects',
    catalogId: 'host.connection_card',
    children: [
      const WidgetbookPageStateCard(
        label: 'First read',
        child: WidgetbookContentFrame(
          child: HostConnectionCard.loading(title: 'Razorpay account'),
        ),
      ),
      for (final status in HostConnectionStatus.values)
        WidgetbookPageStateCard(
          label: status.name,
          child: WidgetbookContentFrame(
            child: HostConnectionCard(
              title: 'Razorpay account',
              status: status,
              statusLabel: status.name,
              accountDetail: 'acc_organizer_demo',
              lines: const ['What this connection does for the host.'],
              warnings: [
                if (status == HostConnectionStatus.broken)
                  'What went wrong, in one sentence.',
              ],
              command: HostConnectionCommand(
                label: 'Connect',
                opensBrowser: true,
                running: status == HostConnectionStatus.checking,
                onPressed: () {},
              ),
              quietCommands: [
                HostConnectionCommand(label: 'Disconnect', onPressed: () {}),
              ],
            ),
          ),
        ),
    ],
  ),
);

@widgetbook.UseCase(
  name: 'Could not load',
  type: OrganizerMessagingBody,
  path: _path,
)
Widget messagingError(BuildContext context) =>
    _body(OrganizerMessagingState(error: StateError('offline')));

@widgetbook.UseCase(
  name: 'Signed-out scope',
  type: OrganizerMessagingScreen,
  path: _path,
)
Widget messagingScreen(BuildContext context) => ProviderScope(
  overrides: [uidProvider.overrideWithValue(const AsyncData(null))],
  child: hostPreview(
    const SizedBox(
      width: WidgetbookPreviewLayout.phoneChromeWidth,
      height: WidgetbookPreviewLayout.hostEditorViewportHeight,
      child: OrganizerMessagingScreen(organizerId: 'preview-organizer'),
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Number connected',
  type: OrganizerWhatsappCard,
  path: _path,
)
Widget whatsappCardConnected(BuildContext context) => hostPreview(
  OrganizerWhatsappCard(
    stage: OrganizerMessagingStage.connected,
    state: OrganizerMessagingState(
      setup: _setup(
        connection: _connection('active'),
        templates: const [_template],
      ),
    ),
    onAction: (_) {},
  ),
);

@widgetbook.UseCase(
  name: 'Last 30 days',
  type: OrganizerMessageCountsTile,
  path: _path,
)
Widget messageCountsTile(BuildContext context) => hostPreview(
  const OrganizerMessageCountsTile(
    HostWhatsappMessageCounts(sent: 286, delivered: 279, read: 251),
  ),
);
