import 'package:catch_host_app/presentation/payments/host_key_connection_controller.dart';
import 'package:catch_host_app/presentation/payments/host_key_connection_section.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/page_preview.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

const _ready = OrganizerKeyConnection(
  connectionId: 'kpc_demo',
  status: OrganizerKeyConnectionStatus.ready,
  mode: OrganizerKeyConnectionMode.live,
);

const _rejected = OrganizerKeyConnection(
  connectionId: 'kpc_demo_stale',
  status: OrganizerKeyConnectionStatus.needsAttention,
  mode: OrganizerKeyConnectionMode.live,
  lastErrorCode: 'keyRejected',
);

@widgetbook.UseCase(
  name: 'Paste a key, ready, needs a fresh key and refused',
  type: HostKeyConnectionSection,
  path: '[P1 product surfaces]/Host operations/Sections',
)
Widget hostKeyConnectionSectionPreview(
  BuildContext context,
) => WidgetbookScrollCatalogFrame(
  title: 'Payouts: connect your own Khalti',
  catalogId: 'host.payout_key_connection',
  children: [
    for (final (label, state) in const [
      ('Ready to connect', HostKeyConnectionState(connections: [])),
      ('Connected live account', HostKeyConnectionState(connections: [_ready])),
      ('Needs a fresh key', HostKeyConnectionState(connections: [_rejected])),
      (
        'Key refused',
        HostKeyConnectionState(
          connections: [],
          error: OrganizerKeyRejectedException(
            OrganizerKeyPaymentProvider.khalti,
          ),
        ),
      ),
    ])
      WidgetbookPageStateCard(
        label: label,
        child: WidgetbookContentFrame(
          child: HostKeyConnectionSection(
            provider: OrganizerKeyPaymentProvider.khalti,
            state: state,
            onConnect: (_) {},
            onCheck: (_) {},
            onDisconnect: (_) {},
            onRefresh: () {},
          ),
        ),
      ),
  ],
);

@widgetbook.UseCase(
  name: 'Organizer connection boundary',
  type: HostKeyConnectionCard,
  path: '[P1 product surfaces]/Host operations/Sections',
)
Widget hostKeyConnectionCardPreview(BuildContext context) =>
    WidgetbookFixtureScope(
      overrides: [
        hostKeyConnectionControllerProvider(
          'org_demo',
          OrganizerKeyPaymentProvider.khalti,
        ).overrideWith(_ConnectedKey.new),
      ],
      child: const WidgetbookScrollCatalogFrame(
        title: 'Payouts',
        catalogId: 'host.payout_key_connection_card',
        children: [
          WidgetbookContentFrame(
            child: HostKeyConnectionCard(
              organizerId: 'org_demo',
              provider: OrganizerKeyPaymentProvider.khalti,
            ),
          ),
        ],
      ),
    );

class _ConnectedKey extends HostKeyConnectionController {
  @override
  Future<HostKeyConnectionState> build(
    String organizerId,
    OrganizerKeyPaymentProvider provider,
  ) async => const HostKeyConnectionState(connections: [_ready]);
}
