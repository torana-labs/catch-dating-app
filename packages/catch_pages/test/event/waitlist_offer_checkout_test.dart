import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_bookings/domain/event_viewer_composition.dart';
import 'package:catch_bookings/domain/event_viewer_state.dart';
import 'package:catch_connections/data/cross_paths_repository.dart';
import 'package:catch_events/data/event_callable_responses.dart';
import 'package:catch_events/events.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_pages/event/event_book_sheet.dart';
import 'package:catch_pages/event/event_detail_dock.dart';
import 'package:catch_pages/event/event_detail_screen.dart';
import 'package:catch_pages/event/event_detail_screen_state.dart';
import 'package:catch_pages/event/event_detail_view_model.dart';
import 'package:catch_pages/event/organizer_event_checkout_controller.dart';
import 'package:catch_pages/event/widgets/organizer_payment_method_sheet.dart';
import 'package:catch_payments/data/payment_repository.dart';
import 'package:catch_payments/data/razorpay_checkout.dart';
import 'package:catch_payments/domain/payment_confirmation_data.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_test_support/analytics_test_helpers.dart';
import 'package:catch_test_support/event_page_fixture.dart';
import 'package:catch_test_support/event_viewer_state_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/host_membership_fixtures.dart';
import 'package:catch_test_support/organizers_test_helpers.dart'
    show FakeOrganizersRepository;
import 'package:catch_test_support/payments/payment_test_fakes.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _l10n = AppLocalizationsEn();
final _now = DateTime(2026, 7, 21, 9);
final _farFuture = DateTime(2100).millisecondsSinceEpoch;
const _paymentId = 'pp_0123456789abcdef0123456789abcdef';
const _acceptAndPay = 'Accept and pay';
const _catchOrigin = EventOrigin(
  mode: EventOriginMode.catchNative,
  bookingAuthority: EventBookingAuthority.catchPlatform,
  rosterAuthority: EventRosterAuthority.catchProjection,
  provider: ExternalBookingProvider.catchPlatform,
);

/// A full event whose paid seats the organizer's own checkout sells.
Event _organizerEvent() =>
    buildEvent(
      priceInPaise: 15000,
      startTime: _now.add(const Duration(days: 1)),
      eventPolicy: EventPolicyBundle.openEvent(
        capacityLimit: 20,
        basePriceInPaise: 15000,
      ),
    ).copyWith(
      eventOrigin: _catchOrigin,
      publicRegistrationEnabled: true,
      publicRegistrationMode: EventPublicRegistrationMode.paid,
    );

/// A paid event outside the default currency: the legacy Catch checkout.
Event _legacyEvent() => buildEvent(
  priceInPaise: 1500,
  currency: 'USD',
  startTime: _now.add(const Duration(days: 1)),
);

EventParticipation _offer(
  Event event, {
  EventWaitlistOfferStatus status = EventWaitlistOfferStatus.active,
}) => buildEventParticipation(
  event: event,
  uid: 'runner-1',
  status: EventParticipationStatus.waitlisted,
  waitlistOfferStatus: status,
  waitlistOfferAcceptedAt: status == EventWaitlistOfferStatus.accepted
      ? _now.subtract(const Duration(minutes: 5))
      : null,
  waitlistOfferExpiresAt: _now.add(const Duration(hours: 1)),
  waitlistOfferId: '${event.id}_runner-1',
);

Map<String, Object?> _quote() => {
  'eventId': 'event-1',
  'eventName': 'Sunday Run',
  'registrationRevision': 1,
  'startTimeMillis': 100,
  'amountPaise': 15000,
  'currency': 'INR',
  'cancellationPolicy': {
    'refundDeadlineMillis': 50,
    'eventStartsAtMillis': 100,
  },
};

Map<String, Object?> _payment({
  String status = 'checkoutReady',
  bool checkout = true,
}) => {
  'paymentId': _paymentId,
  'status': status,
  'amountPaise': 15000,
  'currency': 'INR',
  'mode': 'test',
  'refundedAmountPaise': 0,
  'expiresAtMillis': _farFuture,
  'checkout': checkout
      ? {
          'publicToken': 'rzp_test_oauth_organizer',
          'orderId': 'order_offer1',
          'amountPaise': 15000,
          'currency': 'INR',
          'description': 'Sunday Run',
          'expiresAtMillis': _farFuture,
        }
      : null,
  'cancellationReason': null,
  'cancellationPolicy': {
    'refundDeadlineMillis': 50,
    'eventStartsAtMillis': 100,
  },
  'cancellationQuote': null,
  'eventId': 'event-1',
  'eventName': 'Sunday Run',
  'startTimeMillis': 100,
};

Map<String, Object?> _response({
  Map<String, Object?>? quote,
  Map<String, Object?>? payment,
  bool admitted = false,
}) => {
  'quote': quote,
  'payment': payment,
  'admission': admitted
      ? {
          'eventId': 'event-1',
          'attendeeId': 'attendee-1',
          'status': 'registered',
        }
      : null,
  'serverTimeMillis': 1,
};

/// A paid offer accepted on the server, recording each accept.
class _PaidOfferEventRepository extends FakeEventRepository {
  int acceptCalls = 0;

  @override
  Future<WaitlistOfferAcceptanceCallableResponse> acceptWaitlistOffer({
    required String eventId,
  }) async {
    acceptCalls++;
    acceptedWaitlistOfferEventId = eventId;
    return const WaitlistOfferAcceptanceCallableResponse(
      accepted: true,
      requiresPayment: true,
      booked: false,
    );
  }
}

/// The real repository, with the legacy Catch-collected checkout recorded
/// instead of opening Stripe.
class _RecordingPaymentRepository extends PaymentRepository {
  _RecordingPaymentRepository(super.functions, {super.razorpayFactory})
    : super(
        isWebOverride: false,
        targetPlatformOverride: TargetPlatform.android,
      );

  final legacyCheckouts = <String>[];

  @override
  Future<PaymentConfirmationData> processPayment({
    required String eventId,
    required String currencyCode,
    String? inviteCode,
    String? inviteLinkId,
    String? crossPathsPairHoldId,
    int? shownAmountMinor,
  }) async {
    legacyCheckouts.add(eventId);
    return PaymentConfirmationData(
      paymentId: 'pay_legacy',
      orderId: 'order_legacy',
      amountInPaise: 1500,
      currency: currencyCode,
      eventId: eventId,
    );
  }
}

void main() {
  group('paid waitlist offers on organizer-checkout events', () {
    test('the organizer checkout sells the offers as well as the seats', () {
      expect(paidSalesInApp(_organizerEvent()), (seats: true, offers: true));
    });

    EventDetailBookingDockState dock(
      Event event,
      EventParticipation participation, {
      EventViewerState? viewer,
    }) {
      final sales = paidSalesInApp(event);
      return eventDetailBookingDockStateFrom(
        l10n: _l10n,
        event: event,
        userProfile: buildUser(),
        participation: participation,
        currentViewer: viewer,
        now: _now,
        hasInviteCode: false,
        supportsPaidBookings: true,
        paidSeatsSoldInApp: sales.seats,
        paidOffersSoldInApp: sales.offers,
      );
    }

    test('a paid offer shows the accept-and-pay action, not unavailable', () {
      final event = _organizerEvent();
      final state = dock(
        event,
        _offer(event),
        viewer: viewerFixture(
          route: 'catchWaitlistOffer',
          waitlisted: true,
          price: 15000,
        ),
      );
      expect(state.label, _acceptAndPay);
      expect(
        state.primaryAction,
        EventDetailBookingDockAction.acceptWaitlistOffer,
      );
      expect(state.isPrimaryActionEnabled, isTrue);
      expect(
        state.secondaryAction,
        EventDetailBookingDockAction.declineWaitlistOffer,
      );
    });

    // Backing out of paying leaves the offer accepted on the server, which
    // keeps its seat until it expires.
    test('an accepted, unpaid offer is offered again at list price', () {
      final event = _organizerEvent();
      final accepted = _offer(event, status: EventWaitlistOfferStatus.accepted);
      final viewer = composeEventViewerState(
        EventViewerSources(
          event: event,
          profile: buildUser(),
          participation: accepted,
          now: _now,
          hostMembership: testMembership(),
          publishedPlans: [testPlan()],
        ),
      );
      expect(viewer.canAcceptOffer, isTrue);
      expect(viewer.quotedPriceInPaise, 15000);
      expect(viewer.hostMembership?.memberPriceApplied, isFalse);

      final state = dock(event, accepted, viewer: viewer);
      expect(state.label, _acceptAndPay);
      expect(
        state.primaryAction,
        EventDetailBookingDockAction.acceptWaitlistOffer,
      );
      // No member price, saving or plan upsell applies to the offer.
      expect(state.priceNote, isNull);
      expect(state.membershipNote, isNull);
      expect(state.membershipOffer, isNull);

      // The same holds before the composed viewer state has loaded.
      expect(dock(event, accepted).primaryAction, state.primaryAction);
    });

    test('an expired accepted offer is no longer offered', () {
      final event = _organizerEvent();
      final expired = buildEventParticipation(
        event: event,
        uid: 'runner-1',
        status: EventParticipationStatus.waitlisted,
        waitlistOfferStatus: EventWaitlistOfferStatus.accepted,
        waitlistOfferExpiresAt: _now.subtract(const Duration(minutes: 1)),
      );
      expect(
        dock(event, expired).primaryAction,
        isNot(EventDetailBookingDockAction.acceptWaitlistOffer),
      );
    });
  });

  group('EventDetailDock accepting a paid waitlist offer', () {
    late TestFirebaseFunctions functions;
    late FakeRazorpay razorpay;
    late _RecordingPaymentRepository payments;
    late _PaidOfferEventRepository eventRepository;
    late List<String> commands;
    late Map<String, Map<String, Object?> Function()> replies;

    setUp(() {
      functions = TestFirebaseFunctions();
      razorpay = FakeRazorpay();
      payments = _RecordingPaymentRepository(
        functions,
        razorpayFactory: () => razorpay,
      );
      eventRepository = _PaidOfferEventRepository();
      commands = [];
      replies = {};
      functions.callables['managePublicEventCheckout'] =
          TestHttpsCallable('managePublicEventCheckout')
            ..onCall = (parameters) async {
              final action = (parameters! as Map<Object?, Object?>)['action'];
              commands.add(action! as String);
              return replies[action]!();
            };
    });

    Future<void> pumpDock(
      WidgetTester tester,
      Event event,
      EventParticipation participation,
    ) => pumpEventsTestApp(
      tester,
      Scaffold(
        bottomNavigationBar: EventDetailDock(
          event: event,
          userProfile: buildUser(),
          participation: participation,
          now: _now,
        ),
      ),
      viewerState: viewerFixture(
        route: 'catchWaitlistOffer',
        waitlisted: true,
        price: event.priceInPaise,
      ),
      overrides: [
        organizersRepositoryProvider.overrideWithValue(
          FakeOrganizersRepository(),
        ),
        eventRepositoryProvider.overrideWith((ref) => eventRepository),
        paymentRepositoryProvider.overrideWithValue(payments),
      ],
    );

    Future<void> acceptAndPickGooglePay(WidgetTester tester) async {
      await tester.tap(find.text(_acceptAndPay));
      await tester.pump();
      await pumpFeatureUi(tester);
      expect(find.byType(OrganizerPaymentMethodSheet), findsOneWidget);
      // The payment page shows the server's list-price quote.
      expect(find.text('Pay ₹150'), findsOneWidget);
      await tester.tap(find.text('Google Pay'));
      await pumpFeatureUi(tester);
    }

    Future<void> completeRazorpay(WidgetTester tester) async {
      razorpay.emitSuccess(
        const RazorpaySuccessResponse(
          paymentId: 'pay_1',
          orderId: 'order_offer1',
          signature: 'signature',
        ),
      );
      await tester.pump();
      await pumpFeatureUi(tester);
    }

    testWidgets(
      'an organizer event quotes, prepares and pays through its checkout',
      (tester) async {
        replies['find'] = _response;
        replies['quote'] = () => _response(quote: _quote());
        replies['prepare'] = () => _response(payment: _payment());
        replies['status'] = () => _response(
          payment: _payment(status: 'admitted', checkout: false),
          admitted: true,
        );
        await pumpDock(tester, _organizerEvent(), _offer(_organizerEvent()));

        await acceptAndPickGooglePay(tester);
        expect(eventRepository.acceptCalls, 1);
        expect(commands, ['find', 'quote', 'prepare']);
        expect(razorpay.openCalls.single['order_id'], 'order_offer1');

        await completeRazorpay(tester);
        expect(commands, ['find', 'quote', 'prepare', 'status']);
        expect(payments.legacyCheckouts, isEmpty);
      },
    );

    testWidgets(
      'backing out of the payment page leaves the offer to pay again',
      (tester) async {
        replies['find'] = _response;
        replies['quote'] = () => _response(quote: _quote());
        replies['prepare'] = () => _response(payment: _payment());
        final event = _organizerEvent();
        await pumpDock(tester, event, _offer(event));

        await tester.tap(find.text(_acceptAndPay));
        await tester.pump();
        await pumpFeatureUi(tester);
        Navigator.of(
          tester.element(find.byType(OrganizerPaymentMethodSheet)),
        ).pop();
        await pumpFeatureUi(tester);
        expect(find.byType(OrganizerPaymentMethodSheet), findsNothing);
        expect(razorpay.openCalls, isEmpty);
        expect(commands, ['find', 'quote', 'prepare']);

        // The offer is accepted but unpaid; the dock offers it again, and
        // the checkout resumes the payment the guest started.
        commands.clear();
        replies['find'] = () => _response(payment: _payment());
        replies['status'] = () => _response(
          payment: _payment(status: 'admitted', checkout: false),
          admitted: true,
        );
        await pumpDock(
          tester,
          event,
          _offer(event, status: EventWaitlistOfferStatus.accepted),
        );
        await acceptAndPickGooglePay(tester);
        expect(eventRepository.acceptCalls, 2);
        expect(commands, ['find']);
        expect(razorpay.openCalls.single['order_id'], 'order_offer1');

        await completeRazorpay(tester);
        expect(commands, ['find', 'status']);
        expect(payments.legacyCheckouts, isEmpty);
      },
    );

    testWidgets('a price that went up is shown before it is paid', (
      tester,
    ) async {
      replies['find'] = _response;
      replies['quote'] = () =>
          _response(quote: {..._quote(), 'amountPaise': 18000});
      replies['prepare'] = () => _response(payment: _payment());
      final event = _organizerEvent();
      await pumpDock(tester, event, _offer(event));

      await tester.tap(find.text(_acceptAndPay));
      await tester.pump();
      await pumpFeatureUi(tester);
      // The page said ₹150. Nothing is held or paid until the guest agrees.
      expect(find.byType(OrganizerPaymentMethodSheet), findsNothing);
      expect(commands, ['find', 'quote']);
      expect(find.text('Pay ₹180'), findsOneWidget);
      expect(find.text(_l10n.eventBookSheetPriceRose), findsOneWidget);

      await tester.tap(find.byKey(EventBookSheetKeys.confirm));
      await tester.pump();
      await pumpFeatureUi(tester);
      expect(commands, ['find', 'quote', 'find', 'quote', 'prepare']);
      expect(find.byType(OrganizerPaymentMethodSheet), findsOneWidget);
    });

    // The page once told a guest who closed the payment step that their
    // booking was confirmed.
    for (final (how, offered) in [
      ('booking a place', false),
      ('accepting an offer', true),
    ]) {
      testWidgets('$how: only a guest who has a place is told so', (
        tester,
      ) async {
        replies['find'] = _response;
        replies['quote'] = () => _response(quote: _quote());
        replies['prepare'] = () => _response(payment: _payment());
        final event = _organizerEvent();
        final reporter = RecordingAnalyticsReporter();
        final profile = buildUser();
        await pumpEventsTestApp(
          tester,
          EventDetailScreen(
            enableMapNetworkTiles: false,
            organizerId: event.organizerId,
            eventId: event.id,
          ),
          viewerState: viewerFixture(
            route: offered ? 'catchWaitlistOffer' : 'catchCheckout',
            waitlisted: offered,
            price: event.priceInPaise,
          ),
          overrides: [
            appClockProvider.overrideWithValue(AppClock.custom(() => _now)),
            appAnalyticsProvider.overrideWithValue(reporter.guestAnalytics),
            organizersRepositoryProvider.overrideWithValue(
              FakeOrganizersRepository(),
            ),
            fetchOrganizerProvider(
              event.organizerId,
            ).overrideWith((ref) async => buildOrganizer()),
            watchCrossPathsEventConsentProvider(
              event.id,
              profile.uid,
            ).overrideWith((ref) => Stream.value(null)),
            eventRepositoryProvider.overrideWith((ref) => eventRepository),
            paymentRepositoryProvider.overrideWithValue(payments),
            eventDetailViewModelProvider(event.id).overrideWith(
              (ref) => AsyncData(
                EventDetailViewModel(
                  page: buildEventPage(event),
                  event: event,
                  userProfile: profile,
                  reviews: const [],
                  isAuthenticated: true,
                  isHost: false,
                  isSaved: false,
                  participation: offered ? _offer(event) : null,
                ),
              ),
            ),
          ],
        );
        await pumpFeatureUi(tester);

        Future<void> openPayment() async {
          await tester.tap(find.text(offered ? _acceptAndPay : 'Book event'));
          await tester.pump();
          await pumpFeatureUi(tester);
          if (offered) return;
          await tester.tap(find.byKey(EventBookSheetKeys.confirm));
          await tester.pump();
          await pumpFeatureUi(tester);
        }

        await openPayment();
        Navigator.of(
          tester.element(find.byType(OrganizerPaymentMethodSheet)),
        ).pop();
        await pumpFeatureUi(tester);
        expect(find.text('Booking confirmed!'), findsNothing);
        expect(reporter.names, [
          AnalyticsEvents.eventViewed,
          AnalyticsEvents.eventBookingStarted,
        ]);

        replies['find'] = () => _response(payment: _payment());
        replies['status'] = () => _response(
          payment: _payment(status: 'admitted', checkout: false),
          admitted: true,
        );
        await openPayment();
        await tester.tap(find.text('Google Pay'));
        await pumpFeatureUi(tester);
        await completeRazorpay(tester);
        expect(reporter.names.skip(2), [
          AnalyticsEvents.eventBookingStarted,
          AnalyticsEvents.eventBooked,
        ]);
      });
    }

    testWidgets('an event without organizer checkout keeps the legacy route', (
      tester,
    ) async {
      final event = _legacyEvent();
      expect(usesOrganizerCheckout(event), isFalse);
      await pumpDock(tester, event, _offer(event));

      await tester.tap(find.text(_acceptAndPay));
      await tester.pump();
      await pumpFeatureUi(tester);

      expect(eventRepository.acceptCalls, 1);
      expect(payments.legacyCheckouts, ['event-1']);
      expect(commands, isEmpty);
      expect(find.byType(OrganizerPaymentMethodSheet), findsNothing);
    });
  });
}
