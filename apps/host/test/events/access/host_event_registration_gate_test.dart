import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/access/host_event_manage_section.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_organizers/domain/organizer_authority.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _organizer = buildOrganizer().copyWith(
  publicPage: OrganizerPublicPage.fromJson(const {
    'publishStatus': 'published',
    'indexStatus': 'indexReady',
    'canonicalPath': '/riverside-social',
  }),
);

/// The field as the guest sources screen builds it.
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
      ),
    ),
  );
}

Future<List<bool>> _pump(WidgetTester tester, Event event) async {
  final changes = <bool>[];
  await pumpEventsTestApp(tester, _Field(event, changes.add));
  await pumpFeatureUi(tester);
  // The field is a disclosure: open it to reach its controls.
  await tester.tap(
    find.text(AppLocalizationsEn().hostsHostPublicRegistrationTitle),
  );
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

  // Every market reads the same: the server turns paid mode on only with a
  // ready payment route, and its refusal shows on the field.
  for (final currency in ['INR', 'NPR', 'AUD', 'USD']) {
    testWidgets('a paid $currency event offers paid registration', (
      tester,
    ) async {
      final changes = await _pump(
        tester,
        buildEvent(priceInPaise: 150000, currency: currency),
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
