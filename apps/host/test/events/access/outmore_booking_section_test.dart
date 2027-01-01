import 'dart:async';

import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_constraints.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_host_app/events/access/outmore_booking_block.dart';
import 'package:catch_host_app/events/access/outmore_booking_section.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_organizers/domain/organizer_authority.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _now = DateTime(2026, 9, 15, 12);
final _start = _now.add(const Duration(days: 2));

final _hidden = buildOrganizer();
final _organizer = _hidden.copyWith(
  publicPage: OrganizerPublicPage.fromJson(const {
    'publishStatus': 'published',
    'indexStatus': 'indexReady',
    'canonicalPath': '/riverside-social',
  }),
);

Event _event({
  DateTime? startTime,
  int priceInPaise = 0,
  String currency = 'INR',
  EventLifecycleStatus status = EventLifecycleStatus.active,
  EventConstraints constraints = const EventConstraints(),
  EventPolicyBundle? policy,
}) => buildEvent(
  startTime: startTime ?? _start,
  priceInPaise: priceInPaise,
  currency: currency,
  status: status,
  constraints: constraints,
  eventPolicy: policy,
);

EventPolicyBundle _policy(
  EventAdmissionPolicy admission, {
  EventPricingPolicy pricing = const EventPricingPolicy.fixed(
    MoneyAmount.inPaise(0),
  ),
}) => EventPolicyBundle(admissionPolicy: admission, pricingPolicy: pricing);

final _open = EventPolicyBundle.openEvent(
  capacityLimit: 20,
  basePriceInPaise: 0,
);

/// An event for each reason, and where its row leads.
final _blocked = <(OutmoreBookingBlock, Event, OutmoreBookingFix?)>[
  (
    OutmoreBookingBlock.canceled,
    _event(status: EventLifecycleStatus.cancelled),
    null,
  ),
  (
    OutmoreBookingBlock.started,
    _event(startTime: _now.subtract(const Duration(minutes: 1))),
    null,
  ),
  (
    OutmoreBookingBlock.soldElsewhere,
    _event().copyWith(
      externalBooking: const EventExternalBooking(
        provider: ExternalBookingProvider.generic,
        url: 'https://tickets.example.com/trivia',
      ),
    ),
    OutmoreBookingFix.editEvent,
  ),
  (
    OutmoreBookingBlock.currency,
    _event(priceInPaise: 50000, currency: 'GBP'),
    null,
  ),
  (
    OutmoreBookingBlock.inviteOnly,
    _event(
      policy: _policy(const EventAdmissionPolicy.inviteOnly(capacityLimit: 20)),
    ),
    OutmoreBookingFix.editEvent,
  ),
  (
    OutmoreBookingBlock.approval,
    _event(
      policy: _policy(
        const EventAdmissionPolicy.manualApproval(capacityLimit: 20),
      ),
    ),
    OutmoreBookingFix.whoCanBook,
  ),
  (
    OutmoreBookingBlock.members,
    _event(
      policy: _policy(
        const EventAdmissionPolicy(
          format: EventAdmissionFormat.membersOnly,
          capacityLimit: 20,
          membershipRequired: true,
        ),
      ),
    ),
    OutmoreBookingFix.editEvent,
  ),
  (
    OutmoreBookingBlock.places,
    _event(
      policy: _open,
      constraints: const EventConstraints(maxMen: 10, maxWomen: 10),
    ),
    OutmoreBookingFix.editEvent,
  ),
  (
    OutmoreBookingBlock.price,
    _event(
      priceInPaise: 40000,
      policy: _policy(
        const EventAdmissionPolicy.open(capacityLimit: 20),
        pricing: const EventPricingPolicy(
          basePrice: MoneyAmount.inPaise(40000),
          cohortAdjustments: {
            EventCohortIds.womenInterestedInMen: MoneyAmount.inPaise(-10000),
          },
        ),
      ),
    ),
    OutmoreBookingFix.editEvent,
  ),
];

/// The section as the guest sources screen builds it.
class _Section extends ConsumerWidget {
  const _Section(this.event, {required this.onChanged, required this.onFix});

  final Event event;
  final Future<void> Function(bool on) onChanged;
  final ValueChanged<OutmoreBookingFix> onFix;

  static final mutation = Mutation<void>();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SingleChildScrollView(
      child: OutmoreBookingSection(
        organizer: _organizer,
        event: event,
        now: _now,
        mutation: ref.watch(mutation),
        onChanged: (on) => mutation
            .run(ref, (_) => onChanged(on))
            .then<void>((_) {}, onError: (Object _) {}),
        onFix: onFix,
      ),
    ),
  );
}

final _switch = find.byKey(const ValueKey<String>('outmore-booking-switch'));
final _block = find.byKey(const ValueKey<String>('outmore-booking-blocked'));

Future<void> _pump(
  WidgetTester tester,
  Event event, {
  Future<void> Function(bool on)? onChanged,
  ValueChanged<OutmoreBookingFix>? onFix,
}) async {
  await pumpEventsTestApp(
    tester,
    _Section(
      event,
      onChanged: onChanged ?? (_) async {},
      onFix: onFix ?? (_) {},
    ),
  );
  await pumpFeatureUi(tester);
}

void main() {
  final l10n = AppLocalizationsEn();

  test('booking opens where the catalog has a provider', () {
    // Owner decision (#3186): open NPR, AUD and USD beside INR. GBP has no
    // provider, and a currency no market uses has none either.
    const answers = {
      'INR': true,
      'NPR': true,
      'AUD': true,
      'USD': true,
      'GBP': false,
      'XYZ': false,
    };
    for (final MapEntry(key: currency, value: allowed) in answers.entries) {
      expect(
        standaloneRegistrationCurrency(currency),
        allowed,
        reason: currency,
      );
    }
  });

  test('an open event with one price can take bookings', () {
    for (final event in [_event(), _event(priceInPaise: 150000)]) {
      expect(
        outmoreBookingBlock(organizer: _organizer, event: event, now: _now),
        isNull,
      );
    }
    // Every reason says something of its own.
    expect({
      for (final block in OutmoreBookingBlock.values) block.reason(l10n),
    }, hasLength(OutmoreBookingBlock.values.length));
  });

  test('a hidden page comes before how the event is set up', () {
    final approval = _blocked
        .firstWhere((entry) => entry.$1 == OutmoreBookingBlock.approval)
        .$2;
    expect(
      outmoreBookingBlock(organizer: _hidden, event: approval, now: _now),
      OutmoreBookingBlock.pageHidden,
    );
    expect(OutmoreBookingBlock.pageHidden.fix, OutmoreBookingFix.page);
  });

  for (final (block, event, fix) in _blocked) {
    testWidgets('blocked says why and leads to the fix: ${block.name}', (
      tester,
    ) async {
      final fixes = <OutmoreBookingFix>[];
      await _pump(tester, event, onFix: fixes.add);

      expect(_switch, findsNothing);
      expect(find.text('Not available for this event'), findsOneWidget);
      expect(find.text(block.reason(l10n)), findsOneWidget);
      await tester.tap(_block);
      expect(fixes, [?fix]);
      expect(
        find.byType(CatchLinkRow),
        fix == null ? findsNothing : findsOneWidget,
        reason: 'A chevron only where there is something to fix',
      );
    });
  }

  // Every market reads the same: the server turns paid mode on only with a
  // ready payment route, and its refusal shows under the switch.
  for (final currency in ['INR', 'NPR', 'AUD', 'USD']) {
    testWidgets('a paid $currency event offers booking', (tester) async {
      final changes = <bool>[];
      await _pump(
        tester,
        _event(priceInPaise: 150000, currency: currency),
        onChanged: (on) async => changes.add(on),
      );

      expect(find.text(l10n.hostEventsSourcesBookingPaidNote), findsOneWidget);
      await tester.tap(_switch);
      expect(changes, [true]);
    });
  }

  testWidgets('the switch moves at once and goes back when saving fails', (
    tester,
  ) async {
    final saves = <Completer<void>>[];
    await _pump(
      tester,
      _event(),
      onChanged: (_) {
        saves.add(Completer<void>());
        return saves.last.future;
      },
    );
    bool value() => tester.widget<CatchSettingRow>(_switch).value!;
    expect(value(), isFalse);

    await tester.tap(_switch);
    await tester.pump();
    expect(value(), isTrue);

    saves.single.completeError(StateError('offline'));
    await pumpFeatureUi(tester);
    expect(value(), isFalse);
    expect(find.byType(CatchLocalizedErrorBanner), findsOneWidget);
  });

  testWidgets('a change of mind while the first is saved is kept', (
    tester,
  ) async {
    final asked = <bool>[];
    final saves = <Completer<void>>[];
    await _pump(
      tester,
      _event(),
      onChanged: (on) {
        asked.add(on);
        saves.add(Completer<void>());
        return saves.last.future;
      },
    );
    await tester.tap(_switch);
    await tester.pump();
    await tester.tap(_switch);
    await tester.pump();
    expect(asked, [true, false]);
    expect(tester.widget<CatchSettingRow>(_switch).value, isFalse);

    for (final save in saves) {
      save.complete();
    }
    await pumpFeatureUi(tester);
    expect(tester.widget<CatchSettingRow>(_switch).value, isFalse);
  });

  testWidgets('booking that is open can be closed, whatever changed since', (
    tester,
  ) async {
    final changes = <bool>[];
    await _pump(
      tester,
      _event(
        policy: _policy(
          const EventAdmissionPolicy.manualApproval(capacityLimit: 20),
        ),
      ).copyWith(
        publicRegistrationEnabled: true,
        publicRegistrationMode: EventPublicRegistrationMode.free,
      ),
      onChanged: (on) async => changes.add(on),
    );
    expect(_block, findsNothing);
    await tester.tap(_switch);
    expect(changes, [false]);
  });
}
