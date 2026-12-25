import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/organizer/payments_sign_in_tile.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/page_preview.dart';

const _ready = HostFormPaymentConnection(
  connectionId: 'rpc_demo',
  status: HostFormPaymentConnectionStatus.ready,
  mode: HostFormPaymentMode.live,
  accountId: 'acc_organiser_demo',
  webhookVerified: true,
);

const _needsReconnect = HostFormPaymentConnection(
  connectionId: 'rpc_demo_stale',
  status: HostFormPaymentConnectionStatus.ready,
  mode: HostFormPaymentMode.live,
  accountId: 'acc_organiser_demo',
  webhookVerified: true,
  lastErrorCode: 'refreshRejected',
);

@widgetbook.UseCase(
  name: 'Reading, connect, connected, needs reconnect and unavailable',
  type: PaymentsSignInTile,
  path: '[P1 product surfaces]/Host operations/Sections',
)
Widget paymentsSignInTilePreview(
  BuildContext context,
) => WidgetbookScrollCatalogFrame(
  title: 'Payments: the account guests pay into',
  catalogId: 'host.payments_sign_in_tile',
  children: [
    for (final (label, setup) in const [
      ('First read', null),
      (
        'Ready to connect',
        HostFormPaymentSetup(available: true, connections: []),
      ),
      (
        'Connected',
        HostFormPaymentSetup(available: true, connections: [_ready]),
      ),
      (
        'Needs reconnect',
        HostFormPaymentSetup(available: true, connections: [_needsReconnect]),
      ),
      ('Unavailable', HostFormPaymentSetup(available: false, connections: [])),
    ])
      WidgetbookPageStateCard(
        label: label,
        child: WidgetbookContentFrame(
          child: PaymentsSignInTile(
            provider: signInPaymentProvider,
            state: OrganizerPaymentsState(
              isOwner: true,
              currencyCode: 'INR',
              now: DateTime(2026, 11, 18),
              setup: setup,
            ),
            onConnection: (_, _) {},
          ),
        ),
      ),
  ],
);
