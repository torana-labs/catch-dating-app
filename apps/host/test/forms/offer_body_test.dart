import 'package:catch_forms/domain/forms/host_event_offer.dart';
import 'package:catch_forms/domain/forms/host_offer_payment_request.dart';
import 'package:catch_host_app/forms/host_event_time.dart';
import 'package:catch_host_app/forms/offer_body.dart';
import 'package:catch_host_app/forms/offer_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/forms/forms_fixtures.dart';

final _events = [
  HostOfferEvent(
    id: 'n8',
    name: 'Salt Air Social Run',
    startsAt: DateTime(2026, 11, 15, 6, 30),
  ),
  HostOfferEvent(
    id: 'n22',
    name: 'Half-marathon training: 15K',
    startsAt: DateTime(2026, 11, 22, 6),
  ),
];

class _Calls {
  final chosen = <HostOfferEvent>[];
  final added = <String>[];
  final links = <(String, String)>[];
  int settings = 0;
  int prepare = 0;
  int whatsapp = 0;
  int copy = 0;
  int request = 0;
  int admit = 0;
  int retry = 0;
  int change = 0;
  int create = 0;
  int refresh = 0;
  int close = 0;
}

Future<_Calls> _pump(WidgetTester tester, HostOfferState state) async {
  final calls = _Calls();
  await pumpFormsBody(
    tester,
    HostOfferBody(
      state: state,
      bankChecked: false,
      reference: '',
      manualNote: '',
      onChoose: calls.chosen.add,
      onLoadMoreEvents: () {},
      onAddToPeople: calls.added.add,
      onOpenSettings: () => calls.settings++,
      onPersonalLink: (id, link) => calls.links.add((id, link)),
      onOpenExisting: (_) {},
      onPrepareMessage: () => calls.prepare++,
      onOpenWhatsapp: () => calls.whatsapp++,
      onCopyMessage: () => calls.copy++,
      onSendRequest: () => calls.request++,
      onReference: (_) {},
      onManualNote: (_) {},
      onBankChecked: (_) {},
      onAdmit: () => calls.admit++,
      onRetry: () => calls.retry++,
      onChangeEvent: () => calls.change++,
      onCreateEvent: () => calls.create++,
      onRefreshOffers: () => calls.refresh++,
      onCloseExisting: () => calls.close++,
    ),
  );
  return calls;
}

void main() {
  testWidgets('lists the events to choose from', (tester) async {
    final calls = await _pump(
      tester,
      HostOfferState(stage: HostOfferStage.events, events: _events),
    );

    expect(find.text('Which event'), findsOneWidget);
    expect(find.text('Salt Air Social Run'), findsOneWidget);
    await tester.tap(find.text('Half-marathon training: 15K'));
    expect(calls.chosen.single.id, 'n22');
  });

  test('an offer time is on the event’s own clock', () {
    final at = DateTime.utc(2026, 11, 15, 1);
    expect(hostOfferTime(at, timezone: 'Asia/Kolkata'), contains('6:30'));
    expect(hostOfferTime(at, timezone: 'America/New_York'), contains('8:00'));
    // A record with no zone, or a bad one, reads on this phone's clock.
    expect(
      hostOfferTime(at, timezone: 'Nowhere'),
      hostOfferTime(at, timezone: null),
    );
  });

  final create = find.byKey(const ValueKey('host-offer-create-event'));

  testWidgets('with no event to offer, making one is the one thing to do', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      const HostOfferState(stage: HostOfferStage.events),
    );
    expect(find.text('No upcoming events can take offers.'), findsOneWidget);
    await tester.tap(create);
    expect(calls.create, 1);

    await _pump(
      tester,
      const HostOfferState(stage: HostOfferStage.events, canCreateEvent: false),
    );
    expect(find.text('No upcoming events can take offers.'), findsOneWidget);
    expect(create, findsNothing);
  });

  testWidgets('an event that could not be made says so, with none to choose', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      HostOfferState(
        stage: HostOfferStage.events,
        createError: StateError('offline'),
      ),
    );
    expect(find.byType(CatchLocalizedErrorBanner), findsOneWidget);
    await tester.tap(create);
    expect(calls.create, 1);
  });

  testWidgets('events that load or fail offer nothing else to do', (
    tester,
  ) async {
    await _pump(tester, const HostOfferState(stage: HostOfferStage.loading));
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(create, findsNothing);

    final calls = await _pump(
      tester,
      HostOfferState(
        stage: HostOfferStage.events,
        error: Exception('offline'),
        canRetry: true,
      ),
    );
    expect(find.text('Your events didn’t load'), findsOneWidget);
    expect(create, findsNothing);
    await tester.tap(find.text('Try again'));
    expect(calls.retry, 1);
  });

  testWidgets('the ready offer names who gets it, the hold and the cost', (
    tester,
  ) async {
    await _pump(
      tester,
      HostOfferState(
        stage: HostOfferStage.review,
        events: _events,
        event: _events.first,
        recipients: const ['Tara Menon'],
        amount: '₹499',
        expiresAt: formsNow.add(const Duration(days: 2)),
      ),
    );

    expect(find.text('Who gets it'), findsOneWidget);
    expect(find.text('Tara Menon'), findsOneWidget);
    expect(find.textContaining('The offer is open until'), findsOneWidget);
    expect(
      find.text('The place costs ₹499. Guests pay you directly.'),
      findsOneWidget,
    );
  });

  HostOfferState offered(HostOfferRequestView? request) => HostOfferState(
    stage: HostOfferStage.selected,
    events: _events,
    event: _events.first,
    selected: HostOfferSelected(
      name: 'Tara Menon',
      status: HostOfferStatus.offered,
      expiresAt: formsNow.add(const Duration(days: 2)),
      paymentRequest: request,
    ),
  );
  HostOfferRequestView request(
    HostPaymentRequestStatus email,
    HostPaymentRequestStatus whatsapp, {
    bool sending = false,
    bool failed = false,
  }) => HostOfferRequestView(
    sending: sending,
    failed: failed,
    request: HostOfferPaymentRequest(
      message: 'Hi Tara, please pay ₹499.',
      lanes: {
        HostPaymentRequestLane.email: email,
        HostPaymentRequestLane.whatsapp: whatsapp,
      },
    ),
  );
  final send = find.byKey(const ValueKey('host-offer-send-request'));

  testWidgets('a payment request shows its words before it is sent', (
    tester,
  ) async {
    const ready = HostPaymentRequestStatus.ready;
    final calls = await _pump(tester, offered(request(ready, ready)));
    expect(find.text('Hi Tara, please pay ₹499.'), findsOneWidget);
    expect(find.textContaining('by email and WhatsApp'), findsOneWidget);
    await tester.tap(send);
    expect(calls.request, 1);

    final sending = await _pump(
      tester,
      offered(request(ready, ready, sending: true)),
    );
    await tester.tapAt(tester.getCenter(send));
    expect(sending.request, 0);
  });

  testWidgets('a sent payment request says where it went and cannot be sent '
      'twice', (tester) async {
    await _pump(
      tester,
      offered(
        request(
          HostPaymentRequestStatus.queued,
          HostPaymentRequestStatus.unreachable,
        ),
      ),
    );
    expect(find.text('Sent by email.'), findsOneWidget);
    expect(send, findsNothing);
  });

  testWidgets('a guest no payment request can reach is said so; a failed one '
      'can be tried again', (tester) async {
    const unreachable = HostPaymentRequestStatus.unreachable;
    await _pump(tester, offered(request(unreachable, unreachable)));
    expect(find.textContaining('no email address'), findsOneWidget);
    expect(send, findsNothing);

    final calls = await _pump(
      tester,
      offered(
        request(HostPaymentRequestStatus.ready, unreachable, failed: true),
      ),
    );
    expect(find.textContaining('didn’t send'), findsOneWidget);
    await tester.tap(send);
    expect(calls.request, 1);
  });

  testWidgets('without payment requests the offer says nothing about them', (
    tester,
  ) async {
    await _pump(tester, offered(null));
    expect(
      find.byKey(const ValueKey('host-offer-payment-request')),
      findsNothing,
    );
  });

  testWidgets('a person outside People is added first', (tester) async {
    final calls = await _pump(
      tester,
      HostOfferState(
        stage: HostOfferStage.needsContact,
        events: _events,
        event: _events.first,
        missing: const [HostOfferPerson(id: 'response-tara', name: 'Tara')],
      ),
    );

    expect(find.text('Add to People first'), findsOneWidget);
    await tester.tap(find.widgetWithText(CatchButton, 'Add'));
    expect(calls.added, ['response-tara']);
  });

  testWidgets('an event without offer terms opens its settings', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      HostOfferState(
        stage: HostOfferStage.needsSettings,
        events: _events,
        event: _events.first,
      ),
    );

    await tester.tap(find.text('Open settings'));
    expect(calls.settings, 1);
  });

  testWidgets('a sent offer shows the WhatsApp message it sends', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      HostOfferState(
        stage: HostOfferStage.selected,
        events: _events,
        event: _events.first,
        selected: HostOfferSelected(
          name: 'Tara Menon',
          status: HostOfferStatus.offered,
          expiresAt: formsNow.add(const Duration(days: 2)),
          message:
              'Hi Tara! There is a place for you on the Sunday run. Book '
              'here: ${Brand.webDomain}/o/4fk2',
          canOpenWhatsapp: true,
          admission: const HostOfferAdmission(
            phase: HostOfferAdmissionPhase.check,
          ),
        ),
      ),
    );

    expect(find.text('Tara Menon gets this on WhatsApp'), findsOneWidget);
    expect(find.byKey(const ValueKey('host-offer-signed-in')), findsNothing);
    expect(find.byType(CatchMessagePreview), findsOneWidget);
    await tester.tap(find.text('Open WhatsApp'));
    await tester.tap(find.text('Copy'));
    await tester.ensureVisible(find.text('Check'));
    await tester.tap(find.text('Check'));
    expect([calls.whatsapp, calls.copy, calls.admit], [1, 1, 1]);
  });

  testWidgets('a guest who signed in to the offer shows when', (tester) async {
    await _pump(
      tester,
      HostOfferState(
        stage: HostOfferStage.selected,
        events: _events,
        event: _events.first,
        selected: HostOfferSelected(
          name: 'Tara Menon',
          status: HostOfferStatus.offered,
          expiresAt: formsNow.add(const Duration(days: 2)),
          signedInAt: formsNow,
        ),
      ),
    );

    expect(
      find.text(
        'Tara Menon signed in to this offer ${hostOfferTime(formsNow, timezone: null)}.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a manual payment asks for the reference', (tester) async {
    await _pump(
      tester,
      HostOfferState(
        stage: HostOfferStage.selected,
        events: _events,
        event: _events.first,
        selected: HostOfferSelected(
          name: 'Tara Menon',
          status: HostOfferStatus.offered,
          expiresAt: formsNow.add(const Duration(days: 2)),
          manual: const HostOfferManual(status: HostManualPaymentStatus.none),
        ),
      ),
    );

    expect(find.text('Payment'), findsOneWidget);
    expect(find.byKey(const ValueKey('host-offer-reference')), findsOneWidget);
    expect(find.text('Write the WhatsApp message'), findsOneWidget);
  });

  testWidgets('a failure offers Try again', (tester) async {
    final calls = await _pump(
      tester,
      HostOfferState(
        stage: HostOfferStage.events,
        events: _events,
        error: Exception('offline'),
        canRetry: true,
      ),
    );

    await tester.tap(find.text('Try again'));
    expect(calls.retry, 1);
  });

  testWidgets('offers a new event while none is chosen, then Change event', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      HostOfferState(stage: HostOfferStage.events, events: _events),
    );
    await tester.tap(find.byKey(const ValueKey('host-offer-create-event')));
    expect(calls.create, 1);
    expect(find.text('Change event'), findsNothing);

    final chosen = await _pump(
      tester,
      HostOfferState(
        stage: HostOfferStage.existing,
        events: _events,
        event: _events.first,
        canChangeEvent: true,
        issued: true,
        progress: HostOfferProgress.existing,
        existing: const [
          HostOfferExisting(
            item: {'offerId': 'offer-1'},
            name: 'Tara Menon',
            status: HostOfferStatus.offered,
          ),
        ],
      ),
    );
    expect(find.byKey(const ValueKey('host-offer-create-event')), findsNothing);
    expect(find.text('Loading offer…'), findsOneWidget);
    expect(
      find.text(
        'Offers saved. You still need to send them, and they don’t hold a place.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Change event'));
    await tester.tap(find.text('Refresh offers'));
    expect([chosen.change, chosen.refresh], [1, 1]);
  });

  testWidgets('the ready offer says it holds no place', (tester) async {
    await _pump(
      tester,
      HostOfferState(
        stage: HostOfferStage.review,
        event: _events.first,
        recipients: const ['Tara Menon'],
        amount: 'Free',
      ),
    );
    expect(
      find.text('Creating an offer does not reserve a place.'),
      findsOneWidget,
    );
  });

  testWidgets('an open offer of a selection goes back to every offer, says '
      'what WhatsApp does and gives the admission error', (tester) async {
    final calls = await _pump(
      tester,
      HostOfferState(
        stage: HostOfferStage.selected,
        event: _events.first,
        canCloseExisting: true,
        selected: HostOfferSelected(
          name: 'Tara Menon',
          status: HostOfferStatus.offered,
          expiresAt: DateTime(2026, 11, 14, 20),
          manual: const HostOfferManual(status: HostManualPaymentStatus.none),
          admission: const HostOfferAdmission(
            phase: HostOfferAdmissionPhase.check,
            error: 'This event is full.',
          ),
        ),
      ),
    );
    expect(
      find.text(
        'Opens WhatsApp with a message you can change. Only you can press '
        'Send, and we can’t see whether it arrives or what they reply.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Creating an offer does not reserve a place. '
        'Write at least 3 characters.',
      ),
      findsOneWidget,
    );
    expect(find.text('This event is full.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('host-offer-close-existing')));
    expect(calls.close, 1);
  });
}
