import 'package:catch_host_app/events/events_menu.dart';
import 'package:catch_host_app/organizer/bill_body.dart';
import 'package:catch_host_app/organizer/bill_screen.dart';
import 'package:catch_host_app/organizer/bill_state.dart';
import 'package:catch_host_app/organizer/help_screen.dart';
import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_loading_body.dart';
import 'package:catch_host_app/organizer/refunds_section.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/host_preview.dart';

// The screens and parts the Organizer tab's rows open, and what a host sees
// who may not use one of them.

const _path = '[P1 product surfaces]/Host/Organizer tab';

const _host = OrganizerMember(
  isOwner: false,
  can: OrganizerPermission.doorPick,
  ownerName: 'Meher',
);

@widgetbook.UseCase(
  name: 'A switch the owner has not turned on',
  type: OrganizerLockedBody,
  path: _path,
)
Widget organizerLockedBodyUseCase(BuildContext context) => const CatchRoot(
  child: OrganizerLockedBody(
    member: _host,
    permission: OrganizerPermission.sales,
  ),
);

@widgetbook.UseCase(
  name: 'Before the page is read',
  type: OrganizerLoadingBody,
  path: _path,
)
Widget organizerLoadingBodyUseCase(BuildContext context) =>
    const CatchRoot(child: OrganizerLoadingBody());

@widgetbook.UseCase(
  name: 'People, for a door host',
  type: OrganizerLockedTabScreen,
  path: _path,
)
Widget organizerLockedTabUseCase(BuildContext context) => const CatchRoot(
  child: OrganizerLockedTabScreen(
    title: 'People',
    member: _host,
    permission: OrganizerPermission.guests,
  ),
);

@widgetbook.UseCase(
  name: 'Before the first bill',
  type: OrganizerBillBody,
  path: _path,
)
Widget organizerBillBodyUseCase(BuildContext context) => CatchRoot(
  child: OrganizerBillBody(
    state: OrganizerBillState(
      currencyCode: 'INR',
      now: DateTime(2026, 12, 3),
      bills: const [],
    ),
    onRetry: () {},
  ),
);

@widgetbook.UseCase(
  name: 'Before the organizer loads',
  type: OrganizerBillScreen,
  path: _path,
)
Widget organizerBillScreenUseCase(BuildContext context) =>
    const ProviderScope(child: OrganizerBillScreen(organizerId: 'lantern'));

@widgetbook.UseCase(
  name: 'Guides, terms and privacy',
  type: OrganizerHelpScreen,
  path: _path,
)
Widget organizerHelpScreenUseCase(BuildContext context) =>
    const ProviderScope(child: OrganizerHelpScreen());

@widgetbook.UseCase(
  name: 'Two refunds to make',
  type: OrganizerRefundsSection,
  path: _path,
)
Widget organizerRefundsSectionUseCase(BuildContext context) => hostPreview(
  OrganizerRefundsSection(
    now: DateTime(2026, 12, 3),
    refunds: [
      OrganizerRefund(
        source: OrganizerRefundSource.publicEvent,
        paymentId: 'preview-1',
        amountMinor: 150000,
        currency: 'INR',
        dueSince: DateTime(2026, 11, 30),
        guestName: 'Asha Verma',
        itemName: 'Long Table Supper',
      ),
      OrganizerRefund(
        source: OrganizerRefundSource.form,
        paymentId: 'preview-2',
        amountMinor: 20000,
        currency: 'INR',
        dueSince: DateTime(2026, 12, 3),
      ),
    ],
    onConfirm: (_) {},
  ),
);

@widgetbook.UseCase(
  name: 'For a host who sees sales',
  type: OrganizerRefundsSection,
  path: _path,
)
Widget organizerRefundsSectionHostUseCase(BuildContext context) => hostPreview(
  OrganizerRefundsSection(
    now: DateTime(2026, 12, 3),
    ownerName: 'Mira Shah',
    onConfirm: null,
    refunds: [
      OrganizerRefund(
        source: OrganizerRefundSource.publicEvent,
        paymentId: 'preview-3',
        amountMinor: 150000,
        currency: 'INR',
        dueSince: DateTime(2026, 11, 30),
        guestName: 'Asha Verma',
        itemName: 'Long Table Supper',
      ),
    ],
  ),
);

@widgetbook.UseCase(
  name: 'For someone who runs events',
  type: HostEventsMenu,
  path: _path,
)
Widget hostEventsMenuUseCase(BuildContext context) => hostPreview(
  const HostEventsMenu(organizerId: 'lantern', canChangeEvents: true),
);
