import 'dart:async';

import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_defaults_controller.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_refunds_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_host_app/organizer/page_edit_screen.dart';
import 'package:catch_host_app/organizer/payments_screen.dart';
import 'package:catch_host_app/organizer/profile_edit_screen.dart';
import 'package:catch_host_app/organizer/settings_screen.dart';
import 'package:catch_host_app/organizer/team/access_screen.dart';
import 'package:catch_host_app/organizer/team_screen.dart';
import 'package:catch_host_app/today/host_today_setup_controller.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_organizers/data/organizer_web_address_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_access.dart';
import 'package:catch_organizers/domain/organizer_authority.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_organizers/domain/organizer_web_address.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_payments/data/host_sales_repository.dart';
import 'package:catch_payments/domain/host_organizer_bill.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_payments/domain/organizer_refund.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/misc.dart' show Override;

import 'organizer_fixtures.dart';

/// The Organiser tab capture fixtures: Sea Face Social, live on the web,
/// with October's bill, two photos and a Razorpay account connected.

/// The organizer the captures show, owned by the fixture host.
final Organizer organizerCaptureOrganizer = HostOperationsFixtures
    .primaryOrganizer
    .copyWith(
      appVisibility: OrganizerAppVisibility.discoverable,
      publicPage: OrganizerPublicPage.fromJson({
        'publishStatus': 'published',
        'indexStatus': 'indexReady',
        'canonicalPath': '/seafacesocial',
      }),
      organizerPhotos: [
        for (final position in [0, 1])
          UploadedPhoto.fromUpload(
            url: '',
            storagePath: 'organizers/sea-face/$position.jpg',
            position: position,
          ),
      ],
      hostDefaults: const OrganizerHostDefaults(
        supportedActivityKinds: [ActivityKind.dinner],
      ),
    );

final List<HostOrganizerBill> _bills = [
  organizerBill(),
  organizerBill(
    id: 'bill-sep',
    month: DateTime(2026, 9),
    status: HostOrganizerBillStatus.paid,
    commissionMinor: 1000000,
    capped: true,
  ),
  organizerBill(
    id: 'bill-aug',
    month: DateTime(2026, 8),
    status: HostOrganizerBillStatus.free,
    commissionMinor: 0,
  ),
];

final _ownerRequest = OrganizerTabRequest(
  organizer: organizerCaptureOrganizer,
  uid: HostOperationsFixtures.hostUid,
);

/// The tab once everything is set up, as its owner sees it.
final OrganizerState organizerCaptureTab = OrganizerState(
  organizer: organizerCaptureOrganizer,
  isOwner: true,
  can: OrganizerPermission.everything,
  ownerName: 'Mira',
  pageLive: true,
  hasLink: true,
  numbers: OrganizerNumbers.ready,
  stats: const [
    OrganizerStat(
      kind: OrganizerStatKind.bookings,
      value: 312,
      previousValue: 264,
    ),
    OrganizerStat(
      kind: OrganizerStatKind.ticketSales,
      value: 14800000,
      previousValue: 13300000,
      currencyCode: 'INR',
    ),
    OrganizerStat(
      kind: OrganizerStatKind.pageVisits,
      value: 1240,
      previousValue: 1010,
    ),
    OrganizerStat(kind: OrganizerStatKind.followers, value: 428),
  ],
  payments: OrganizerConnection.ready,
  paymentsProvider: 'Razorpay',
  memberCount: 12,
  planCount: 2,
  whatsapp: OrganizerConnection.ready,
  agentCount: 2,
  accountName: 'Mira',
);

/// The refunds a capture's organizer still has to make.
Override organizerCaptureRefunds(List<OrganizerRefund> refunds) =>
    organizerRefundsControllerProvider.overrideWith2(
      (_) => _CaptureRefunds(refunds),
    );

/// The refunds left to make by hand: none by default, as for an organizer
/// whose provider refunds by itself.
class _CaptureRefunds extends OrganizerRefundsController {
  _CaptureRefunds(this._refunds);

  final List<OrganizerRefund> _refunds;

  @override
  Future<OrganizerRefundsState> build(String organizerId) =>
      Future.value(OrganizerRefundsState(refunds: _refunds));
}

class _CapturePaymentSetup extends HostFormPaymentController {
  _CapturePaymentSetup(this._value);

  final AsyncValue<HostFormPaymentSetupState> _value;

  @override
  Future<HostFormPaymentSetupState> build(String organizerId) =>
      switch (_value) {
        AsyncData(:final value) => Future.value(value),
        AsyncError(:final error, :final stackTrace) => Future.error(
          error,
          stackTrace,
        ),
        _ => Completer<HostFormPaymentSetupState>().future,
      };
}

/// The Razorpay connection connected and ready.
final organizerCapturePaymentReady = AsyncData(
  HostFormPaymentSetupState(setup: razorpaySetup()),
);

/// The organizer screens' reads answered with the fixture organizer. The
/// Razorpay connection answers [payment], connected and ready by default:
/// still loading, failed, or mid-connect for the payout state captures.
List<Override> organizerCaptureOverrides({
  AsyncValue<HostFormPaymentSetupState>? payment,
  OrganizerState? tab,
  List<OrganizerRefund> refunds = const [],
  OrganizerConnection payments = OrganizerConnection.ready,
  HostMessagingSetup? whatsapp,
  List<HostAttentionItem> setup = const [],
  DateTime? now,
  OrganizerAccess access = const OrganizerAccess(
    hosts: {
      HostOperationsFixtures.coHostUid: [
        'events',
        'door',
        'page',
        'guests',
        'messages',
      ],
    },
  ),
}) => [
  watchOrganizerAccessProvider(
    organizerCaptureOrganizer.id,
  ).overrideWithValue(AsyncData(access)),
  organizerTabControllerProvider(
    _ownerRequest,
  ).overrideWithValue(tab ?? organizerCaptureTab),
  // What there is to do, read beside the tab's own state.
  organizerPaymentsProvider(
    _ownerRequest,
  ).overrideWithValue((provider: 'Razorpay', connection: payments)),
  if (whatsapp != null)
    hostMessagingSetupProvider(
      organizerCaptureOrganizer.id,
    ).overrideWithValue(AsyncData(whatsapp)),
  organizerWebAddressStandingProvider(
    organizerCaptureOrganizer.id,
  ).overrideWithBuild(
    (ref, notifier) =>
        const WebAddressStanding(available: false, canManage: false),
  ),
  hostTodaySetupProvider(_ownerRequest).overrideWithValue(setup),
  appClockProvider.overrideWithValue(
    AppClock.custom(() => now ?? organizerNow),
  ),
  hostFormPaymentControllerProvider.overrideWith2(
    (_) => _CapturePaymentSetup(payment ?? organizerCapturePaymentReady),
  ),
  organizerCaptureRefunds(refunds),
  hostOrganizerBillsProvider.overrideWith(
    (ref, organizerId) => Stream.value(_bills),
  ),
  hostSalesSummaryProvider(
    organizerId: organizerCaptureOrganizer.id,
    month: HostSalesMonth.of(organizerNow),
  ).overrideWithValue(
    AsyncData(
      HostSalesSummary(
        month: HostSalesMonth.of(organizerNow),
        paymentCount: 96,
        placeCount: 148,
        amountMinor: 7400000,
        refundedMinor: 150000,
        providerFeeMinor: 174600,
      ),
    ),
  ),
  hostEventDefaultsControllerProvider(
    organizerCaptureOrganizer.id,
  ).overrideWithValue(
    const HostEventDefaultsState(
      status: HostEventDefaultsStatus.ready,
      preferences: ManagerEventSetupPreferences(
        currency: 'INR',
        collectionPreference: EventCollectionPreference.catchCheckout,
        paymentInstructions: 'Pay by UPI, then show the receipt at the door.',
      ),
      collectionMethods: OrganizerCollectionMethods(
        localTransfer: LocalTransferMethod(
          enabled: true,
          rail: 'upi',
          payee: 'seafacesocial@okbank',
        ),
      ),
    ),
  ),
  managerEventSetupDefaultsViewProvider(
    organizerCaptureOrganizer.id,
  ).overrideWithValue(
    AsyncData(
      ManagerEventSetupDefaultsView(
        organizerId: organizerCaptureOrganizer.id,
        sourceCoverage: ManagerEventSetupDefaultsCoverage.complete,
        collectionMethods: const OrganizerCollectionMethods(
          localTransfer: LocalTransferMethod(
            enabled: true,
            rail: 'upi',
            payee: 'seafacesocial@okbank',
          ),
        ),
      ),
    ),
  ),
  hostOrganizerBillingStatusProvider.overrideWith(
    (ref, organizerId) async => HostOrganizerBillingStatus(
      trial: HostTrialStatus(
        state: HostTrialState.active,
        startsAt: DateTime(2026, 10, 20),
        endsAt: DateTime(2026, 11, 19),
        daysLeft: 12,
      ),
    ),
  ),
  appPackageInfoProvider.overrideWith(
    (ref) => (version: '4.0.1', buildNumber: '401'),
  ),
];

Widget organizerTabCapture() =>
    OrganizerScreen(initialOrganizerId: organizerCaptureOrganizer.id);

Widget organizerPageEditCapture() =>
    OrganizerPageEditScreen(initialOrganizerId: organizerCaptureOrganizer.id);

Widget organizerPaymentsCapture() =>
    OrganizerPaymentsScreen(organizerId: organizerCaptureOrganizer.id);

Widget organizerTeamCapture() =>
    OrganizerTeamScreen(organizerId: organizerCaptureOrganizer.id);

/// What the owner set for the co-host in the captures.
Widget organizerHostAccessCapture() => OrganizerHostAccessScreen(
  organizerId: organizerCaptureOrganizer.id,
  hostId: HostOperationsFixtures.coHostUid,
);

Widget organizerSettingsCapture() =>
    OrganizerSettingsScreen(initialOrganizerId: organizerCaptureOrganizer.id);

/// The host's own name and bio, the page Settings opens to change them.
Widget organizerProfileEditCapture() =>
    HostProfileEditScreen(hostProfile: HostOperationsFixtures.hostProfile);

/// The page editor for an organizer the host runs but does not own: read-only
/// details, with the logo and photos still theirs to change.
Widget organizerManagerPageEditCapture() => OrganizerPageEditScreen(
  initialOrganizerId: HostOperationsFixtures.coHostedOrganizer.id,
);
