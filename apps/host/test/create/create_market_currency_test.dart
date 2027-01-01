import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_policy_handlers.dart';
import 'package:catch_host_app/create/create_policy_values.dart';
import 'package:catch_host_app/create/create_preview.dart';
import 'package:catch_host_app/create/create_requirements.dart';
import 'package:catch_host_app/create/create_tickets_body.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A new event is priced in its organizer's market currency, and a saved
// one keeps its own (GitHub #3186).

final _today = DateTime(2026, 12, 22);
final _l10n = AppLocalizationsEn();

final _draft = EventDraft(
  id: 'draft-1',
  organizerId: 'club-1',
  savedAt: _today,
  name: 'Lantern Lane Quiz',
  activityKind: 'pubQuiz',
  price: '499',
  capacity: '24',
);

CreateFlowState _state(String city, {CreateEditFacts? edit}) => CreateFlowState(
  organizer: buildOrganizer(
    name: 'Lantern Lane Social',
    locationCityId: city,
    locationMarketId: city,
  ),
  draft: _draft,
  edit: edit,
);

String _symbol(String currency) =>
    currencyDefinitionForCode(currency).symbol.trim();

CreatePolicyHandlers _policy() => CreatePolicyHandlers(
  onAdmission: (_) {},
  onInviteCode: (_) {},
  onCohortCaps: (_) {},
  onMaxMen: (_) {},
  onMaxWomen: (_) {},
  onDemandPricing: (_) {},
  onDemandStep: (_) {},
  onDemandMax: (_) {},
  onAgeRange: (_, _) {},
  onCancellationPolicy: (_) {},
);

Future<void> _pumpTickets(WidgetTester tester, CreateFlowState state) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        child: CatchScreen(
          body: CatchPageBody(
            child: CreateTicketsBody(
              state: state,
              onSellElsewhere: (_) {},
              onPrice: (_) {},
              onPlaces: (_) {},
              policy: _policy(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  const markets = [
    ('np-p3-kathmandu', 'NPR'),
    ('in-mh-mumbai', 'INR'),
    ('au-nsw-sydney', 'AUD'),
  ];

  group('a new event', () {
    for (final (city, currency) in markets) {
      test('for an organizer pricing in $currency sends its terms in it', () {
        expect(createCurrencyOf(_state(city)), currency);
        for (final includePolicy in [false, true]) {
          final terms = createAdmissionTerms(
            _draft,
            refundPolicy: 'standard',
            includePolicy: includePolicy,
            currencyCode: createCurrencyOf(_state(city)),
          );
          expect(terms.currency, currency);
          expect(terms.priceInPaise, 49900);
        }
      });

      testWidgets('for an organizer pricing in $currency shows its symbol', (
        tester,
      ) async {
        await _pumpTickets(tester, _state(city));
        expect(find.text(_l10n.hostCreatePricePerPlace), findsOneWidget);
        expect(find.text(_symbol(currency)), findsOneWidget);
      });
    }

    testWidgets('of a Nepal organizer shows rupees of Nepal, not of India', (
      tester,
    ) async {
      await _pumpTickets(tester, _state('np-p3-kathmandu'));
      expect(find.text('Rs'), findsOneWidget);
      expect(find.text('₹'), findsNothing);
    });
  });

  group('a saved event', () {
    final event = buildEvent(priceInPaise: 49900).copyWith(currency: 'NPR');
    final edit = CreateEditFacts(
      event: event,
      scheduleLocked: false,
      policyLocked: false,
    );

    test('keeps its stored currency whatever the organizer market', () {
      expect(createCurrencyOf(_state('in-mh-mumbai', edit: edit)), 'NPR');
      expect(createCurrencyOf(_state('au-nsw-sydney', edit: edit)), 'NPR');
    });

    testWidgets('shows its stored currency by the price', (tester) async {
      await _pumpTickets(
        tester,
        _state(
          'in-mh-mumbai',
          edit: edit,
        ).copyWith(draft: editDraftFromEvent(event, savedAt: _today)),
      );
      expect(find.text(_symbol('NPR')), findsOneWidget);
      expect(find.text('₹'), findsNothing);
    });
  });

  testWidgets('the preview shows the price in its currency, paise and all', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (inner) {
            context = inner;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    String place(String city, String price) => CreatePreview.of(
      context,
      _state(city).copyWith(
        draft: _draft.copyWith(price: price, meetingPoint: 'Lantern Lane'),
      ),
    ).place;
    expect(place('au-nsw-sydney', '14'), r'Lantern Lane · A$14');
    expect(place('in-mh-mumbai', '499.50'), 'Lantern Lane · ₹499.50');
    expect(place('in-mh-mumbai', '0'), 'Lantern Lane');
  });

  group('a price over the highest one', () {
    test('stops the step, and the highest itself does not', () {
      CreateProblem? problem(String price) => createTicketsProblem(
        _state('in-mh-mumbai').copyWith(draft: _draft.copyWith(price: price)),
      );
      expect(problem('1000000'), isNull);
      expect(problem('1000000.01'), CreateProblem.priceTooHigh);
      expect(problem(''), CreateProblem.price);
    });

    testWidgets('is said in the field', (tester) async {
      await _pumpTickets(
        tester,
        _state('in-mh-mumbai').copyWith(
          draft: _draft.copyWith(price: '1000001'),
          problems: {CreateProblem.priceTooHigh},
        ),
      );
      expect(find.text('The highest price is ₹10,00,000'), findsOneWidget);
    });
  });

  group('whole units become minor units by the currency exponent', () {
    test('two decimal places for the currencies sold today', () {
      for (final currency in ['INR', 'NPR', 'AUD', 'USD']) {
        expect(createPriceMinor('499', currencyCode: currency), 49900);
      }
    });

    test('none for a currency without minor units', () {
      expect(createPriceMinor('1500', currencyCode: 'JPY'), 1500);
      expect(createPriceMinor('-1', currencyCode: 'JPY'), isNull);
      expect(createPriceMinor('', currencyCode: 'JPY'), isNull);
      final terms = createAdmissionTerms(
        _draft.copyWith(price: '1500'),
        refundPolicy: 'standard',
        includePolicy: false,
        currencyCode: 'JPY',
      );
      expect(terms.priceInPaise, 1500);
    });

    test('a starting price reads back in whole units the same way', () {
      String? price(String currency, int minor) => createDraftWithSetupDefaults(
        _draft.copyWith(price: null),
        ManagerEventSetupPreferences(
          currency: currency,
          startingPriceMinor: minor,
        ),
        keepCancellation: true,
      ).price;
      expect(price('NPR', 150000), '1500');
      expect(price('JPY', 1500), '1500');
    });

    test('a saved price reads back in whole units the same way', () {
      String? price(String currency, int minor) => createDraftFromSaved(
        _draft.copyWith(price: null),
        PrivateEventBasicSummary(
          eventId: 'event-1',
          organizerId: 'club-1',
          setupRevision: 1,
          name: 'Lantern Lane Quiz',
          city: const EventSetupCity(
            cityId: 'in-mh-mumbai',
            marketId: 'in-mh-mumbai',
          ),
          localDate: '2026-12-29',
          localStartTime: '19:30',
          timezone: 'Asia/Kolkata',
          startTimeMillis: 1798552800000,
          status: 'active',
          setupDefaults: const <String, Object?>{},
          detailsConfigured: true,
          eventPreferences: null,
          eventDetails: PrivateEventDetailsSnapshot(
            admissionTerms: PrivateEventAdmissionTerms(
              capacityLimit: 24,
              priceInPaise: minor,
              currency: currency,
              cancellationPolicyId: 'standard',
            ),
          ),
        ),
      ).price;
      expect(price('NPR', 150000), '1500');
      expect(price('JPY', 1500), '1500');
    });

    test('a price with paise is sent, kept and read back whole', () {
      final typed = _draft.copyWith(price: '499.50');
      final terms = createAdmissionTerms(
        typed,
        refundPolicy: 'standard',
        includePolicy: false,
      );
      expect(terms.priceInPaise, 49950);
      final resumed = createDraftFromSaved(
        typed.copyWith(price: null),
        PrivateEventBasicSummary(
          eventId: 'event-1',
          organizerId: 'club-1',
          setupRevision: 1,
          name: 'Lantern Lane Quiz',
          city: const EventSetupCity(
            cityId: 'in-mh-mumbai',
            marketId: 'in-mh-mumbai',
          ),
          localDate: '2026-12-29',
          localStartTime: '19:30',
          timezone: 'Asia/Kolkata',
          startTimeMillis: 1798552800000,
          status: 'active',
          setupDefaults: const <String, Object?>{},
          detailsConfigured: true,
          eventPreferences: null,
          eventDetails: PrivateEventDetailsSnapshot(admissionTerms: terms),
        ),
      );
      expect(resumed.price, '499.50');
    });

    test("an organizer's starting price keeps its paise", () {
      final draft = createDraftWithSetupDefaults(
        _draft.copyWith(price: null),
        const ManagerEventSetupPreferences(
          startingPriceMinor: 49950,
          currency: 'INR',
        ),
        keepCancellation: false,
      );
      expect(draft.price, '499.50');
    });

    test('free is free however it is typed', () {
      for (final price in ['0', '0.00']) {
        expect(
          createCancellationPolicy(
            _draft.copyWith(price: price),
            refundPolicy: 'standard',
          ),
          EventCancellationPolicyId.notApplicable,
          reason: price,
        );
      }
    });

    test('an event sold elsewhere reads back as one, with its page', () {
      const page = 'https://example.com/night';
      EventDraft saved(PrivateEventSettings settings) => createDraftFromSaved(
        _draft,
        PrivateEventBasicSummary(
          eventId: 'event-1',
          organizerId: 'club-1',
          setupRevision: 1,
          name: 'Lantern Lane Quiz',
          city: const EventSetupCity(
            cityId: 'in-mh-mumbai',
            marketId: 'in-mh-mumbai',
          ),
          localDate: '2026-12-29',
          localStartTime: '19:30',
          timezone: 'Asia/Kolkata',
          startTimeMillis: 1798552800000,
          status: 'active',
          setupDefaults: const <String, Object?>{},
          detailsConfigured: true,
          eventPreferences: null,
          eventSettings: settings,
        ),
      );
      final elsewhere = saved(
        const PrivateEventSettings(externalBookingUrl: page),
      );
      expect(elsewhere.externalBookingMode, isTrue);
      expect(elsewhere.externalEventUrl, page);
      expect(saved(const PrivateEventSettings()).externalBookingMode, isFalse);
    });
  });
}
