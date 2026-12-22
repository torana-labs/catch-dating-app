import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/access/host_event_manage_section.dart';
import 'package:catch_host_app/presentation/payments/host_key_connection_controller.dart';
import 'package:catch_organizers/domain/organizer_authority.dart';
import 'package:catch_payments/data/organizer_key_connection_repository.dart';
import 'package:catch_payments/domain/organizer_key_connection.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _KeyConnections extends Fake implements OrganizerKeyConnectionRepository {
  _KeyConnections(this.connections);

  final List<OrganizerKeyConnection> connections;

  @override
  Future<List<OrganizerKeyConnection>> list({
    required OrganizerKeyPaymentProvider provider,
    required String organizerId,
  }) async {
    expect(provider, OrganizerKeyPaymentProvider.khalti);
    expect(organizerId, 'club-1');
    return connections;
  }
}

OrganizerKeyConnection _khalti(OrganizerKeyConnectionStatus status) =>
    OrganizerKeyConnection(
      connectionId: 'kpc_${status.name}',
      status: status,
      mode: OrganizerKeyConnectionMode.live,
    );

final _organizer = buildOrganizer().copyWith(
  publicPage: OrganizerPublicPage.fromJson(const {
    'publishStatus': 'published',
    'indexStatus': 'indexReady',
    'canonicalPath': '/riverside-social',
  }),
);

/// The field as the guest sources screen builds it, readiness included.
class _Field extends ConsumerWidget {
  const _Field(this.event, this.onChanged);

  final Event event;
  final ValueChanged<bool> onChanged;

  static final _mutation = Mutation<void>();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SingleChildScrollView(
      child: HostPublicRegistrationField(
        organizer: _organizer,
        event: event,
        mutation: ref.watch(_mutation),
        onChanged: onChanged,
        // As the guest sources screen asks it.
        paidCheckoutReady: paidRegistrationCheckoutReady(
          event,
          connectionReady: (provider) => switch (ref.watch(
            hostKeyConnectionControllerProvider(_organizer.id, provider),
          )) {
            AsyncData(:final value) => value.ready,
            _ => false,
          },
        ),
      ),
    ),
  );
}

Future<List<bool>> _pump(
  WidgetTester tester,
  Event event, {
  List<OrganizerKeyConnection>? khalti,
}) async {
  final changes = <bool>[];
  await pumpEventsTestApp(
    tester,
    _Field(event, changes.add),
    overrides: [
      if (khalti != null)
        organizerKeyConnectionRepositoryProvider.overrideWithValue(
          _KeyConnections(khalti),
        ),
    ],
  );
  await pumpFeatureUi(tester);
  // The field is a disclosure: open it to reach its controls.
  await tester.tap(find.text('Outmore registration'));
  await pumpFeatureUi(tester);
  return changes;
}

final _enablePaid = find.widgetWithText(
  CatchButton,
  'Enable paid registration',
);

void main() {
  test('standalone registration opens where the catalog has a provider', () {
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

  test('the Host reads key connections only where the server cannot '
      'alone', () {
    // Razorpay and Stripe accounts are read by the server alone.
    for (final currency in ['INR', 'AUD', 'USD']) {
      expect(paidRegistrationKeyProviders(currency), isNull, reason: currency);
    }
    // Nepal's Khalti counts; eSewa has no server route yet (#2716).
    expect(paidRegistrationKeyProviders('NPR'), [
      OrganizerKeyPaymentProvider.khalti,
    ]);
  });

  testWidgets('a paid Nepal event without a ready Khalti connection cannot '
      'open paid registration', (tester) async {
    final changes = await _pump(
      tester,
      buildEvent(priceInPaise: 150000, currency: 'NPR'),
      khalti: [_khalti(OrganizerKeyConnectionStatus.needsAttention)],
    );

    expect(tester.widget<CatchButton>(_enablePaid).onPressed, isNull);
    expect(
      find.text(
        'Connect your merchant account in Payments and billing before '
        'adding a fee.',
      ),
      findsOneWidget,
    );
    expect(changes, isEmpty);
  });

  testWidgets('a paid Nepal event with a ready Khalti connection can open '
      'paid registration', (tester) async {
    final changes = await _pump(
      tester,
      buildEvent(priceInPaise: 150000, currency: 'NPR'),
      khalti: [_khalti(OrganizerKeyConnectionStatus.ready)],
    );

    await tester.tap(_enablePaid);
    expect(changes, [true]);
  });

  // India, Australia and the United States keep the server check.
  for (final currency in ['INR', 'AUD', 'USD']) {
    testWidgets('a paid $currency event offers paid registration with no '
        'Host-side read', (tester) async {
      final changes = await _pump(
        tester,
        buildEvent(priceInPaise: 50000, currency: currency),
      );

      await tester.tap(_enablePaid);
      expect(changes, [true]);
    });
  }

  testWidgets('a paid GBP event cannot open registration', (tester) async {
    final changes = await _pump(
      tester,
      buildEvent(priceInPaise: 50000, currency: 'GBP'),
    );

    expect(tester.widget<CatchButton>(_enablePaid).onPressed, isNull);
    expect(changes, isEmpty);
  });
}
