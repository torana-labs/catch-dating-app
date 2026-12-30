import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_platform/theme/material_sdk_bridge.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A Tuesday afternoon in November.
final organizerNow = DateTime(2026, 11, 8, 15);

const organizerOwnerUid = 'meher';
const organizerHostUid = 'dev';

/// Lantern Lane Social: an owner, a host, trivia and suppers.
Organizer lanternLane({
  String? instagramHandle = 'lanternlane.social',
  List<UploadedPhoto> photos = const [],
  int followers = 1284,
}) => buildOrganizer(
  id: 'lantern-lane',
  name: 'Lantern Lane Social',
  description: 'We started with one quiz in a Bandra bar.',
  area: 'Bandra West',
  hostUserId: organizerOwnerUid,
  ownerUserId: organizerOwnerUid,
  hostUserIds: const [organizerOwnerUid, organizerHostUid],
  hostProfiles: const [
    OrganizerHostProfile(
      uid: organizerOwnerUid,
      displayName: 'Meher',
      role: OrganizerHostRole.owner,
    ),
    OrganizerHostProfile(uid: organizerHostUid, displayName: 'Dev Patel'),
  ],
  createdAt: DateTime(2023, 3),
  instagramHandle: instagramHandle,
  organizerPhotos: photos,
  memberCount: followers,
  hostDefaults: const OrganizerHostDefaults(
    primaryActivityKind: ActivityKind.pubQuiz,
    supportedActivityKinds: [ActivityKind.dinner],
  ),
);

HostOrganizerBill organizerBill({
  String id = 'bill-oct',
  DateTime? month,
  HostOrganizerBillStatus status = HostOrganizerBillStatus.sent,
  int salesMinor = 14800000,
  int commissionMinor = 740000,
  int? capMinor = 1000000,
  bool capped = false,
  int events = 9,
  DateTime? dueAt,
  String? paymentUrl = 'https://rzp.io/i/bill',
  int refundCreditAppliedMinor = 0,
  int refundCreditCarriedMinor = 0,
  bool hasMessageCharges = false,
}) => HostOrganizerBill(
  billId: id,
  month: month ?? DateTime(2026, 10),
  status: status,
  paymentCount: 120,
  eventCount: events,
  grossMinor: salesMinor,
  refundedMinor: 0,
  providerFeeMinor: 0,
  commissionMinor: commissionMinor,
  capMinor: capMinor,
  capped: capped,
  trialWaivedMinor: 0,
  gstRegistered: false,
  gstMinor: 0,
  totalMinor: commissionMinor,
  invoiceNumber: null,
  dueAt: dueAt ?? DateTime(2026, 11, 15),
  paymentUrl: paymentUrl,
  paidAt: null,
  paidMinor: null,
  refundCreditAppliedMinor: refundCreditAppliedMinor,
  refundCreditCarriedMinor: refundCreditCarriedMinor,
  hasMessageCharges: hasMessageCharges,
);

HostFormPaymentSetup razorpaySetup({
  bool ready = true,
  bool connected = true,
  String? lastErrorCode,
  HostFormPaymentConnectionStatus? status,
  HostFormPaymentMode mode = HostFormPaymentMode.live,
}) => HostFormPaymentSetup(
  available: true,
  connections: [
    if (connected)
      HostFormPaymentConnection(
        connectionId: 'conn-1',
        status:
            status ??
            (ready
                ? HostFormPaymentConnectionStatus.ready
                : HostFormPaymentConnectionStatus.needsAttention),
        mode: mode,
        accountId: 'acc_LanternLane',
        webhookVerified: true,
        lastErrorCode: lastErrorCode,
      ),
  ],
);

/// Pumps a whole Host page, which brings its own bar and scrolling.
Future<void> pumpOrganizerPage(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: MaterialSdkBridge.builder(),
      home: page,
    ),
  );
  await tester.pump();
}

/// Pumps [body] in a phone-sized system screen with an optional dock.
Future<void> pumpOrganizerBody(
  WidgetTester tester,
  Widget body, {
  CatchDock? dock,
  String title = 'Page',
  CatchTitleCard? Function(BuildContext context)? titleCard,
  Size size = const Size(390, 2400),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: MaterialSdkBridge.builder(),
      home: CatchRoot(
        child: Builder(
          builder: (context) => CatchScreen(
            topBar: titleCard == null
                ? null
                : CatchTopBar(
                    variant: CatchTopBarVariant.tool,
                    title: title,
                    back: const CatchTopBarBack(),
                  ),
            titleCard: titleCard?.call(context),
            body: body,
            dock: dock,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}
