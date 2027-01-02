import 'package:catch_host_app/create/host_event_membership_rules_controller.dart';
import 'package:catch_host_app/create/hosted_event_membership_rules_section.dart';
import 'package:catch_payments/domain/host_membership_admin.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

typedef _Saved = ({Map<String, int?> percentOff, int? hours, bool membersOnly});

final _saved = <_Saved>[];
Object? _failure;
bool _unreadable = false;

class _Rules extends HostEventMembershipRulesController {
  @override
  Future<HostEventMembershipRules> build(String eventId) async => _unreadable
      ? throw StateError('offline')
      : HostEventMembershipRules.fromResponse({
          'eventId': eventId,
          'rules': {
            'memberPriceOverrides': [
              {'planId': 'gold', 'priceInPaise': 0},
            ],
            'earlyAccessHours': null,
            'generalSaleOpensAtMillis': null,
            'membersOnly': false,
            'revision': 3,
          },
          'plans': [
            for (final plan in ['gold', 'silver'])
              {
                'planId': plan,
                'name': plan,
                'status': 'published',
                'benefits': [
                  {'type': 'earlyAccess'},
                ],
              },
          ],
        });

  @override
  Future<void> save({
    required List<HostEventMemberPriceOverride> overrides,
    required int? earlyAccessHours,
    required bool membersOnly,
  }) async {
    if (_failure case final failure?) throw failure;
    _saved.add((
      percentOff: {for (final item in overrides) item.planId: item.percentOff},
      hours: earlyAccessHours,
      membersOnly: membersOnly,
    ));
  }
}

void main() {
  setUp(() {
    _saved.clear();
    _failure = null;
    _unreadable = false;
  });

  Finder percent(String plan) => find.descendant(
    of: find.byKey(ValueKey('membership-rules-percent-$plan')),
    matching: find.byType(EditableText),
  );

  Future<void> save(WidgetTester tester) async {
    final button = find.byKey(const ValueKey('membership-rules-save'));
    await ensureCentered(tester, button);
    await tester.tap(
      find.descendant(of: button, matching: find.byType(InkWell)),
    );
    await pumpFeatureUi(tester);
  }

  testWidgets(
    'a free place reads 100%, and every plan keeps its own discount',
    (tester) async {
      await pumpEventsTestApp(
        tester,
        const CatchRoot(
          child: CatchScreen(
            body: CatchPageBody.sections([
              HostedEventMembershipRulesSection(eventId: 'event-1'),
            ]),
          ),
        ),
        overrides: [
          hostEventMembershipRulesControllerProvider(
            'event-1',
          ).overrideWith(_Rules.new),
        ],
      );
      await pumpFeatureUi(tester);
      expect(
        tester.widget<EditableText>(percent('gold')).controller.text,
        '100',
      );

      await tester.enterText(percent('gold'), '');
      await tester.enterText(percent('silver'), '25');
      _failure = StateError('offline');
      await save(tester);
      // It stays over Save until the next try.
      await pumpFeatureUiFor(tester, const Duration(seconds: 20));
      expect(find.byType(CatchLocalizedErrorBanner), findsOneWidget);

      _failure = null;
      await save(tester);
      expect(find.byType(CatchLocalizedErrorBanner), findsNothing);
      expect(_saved.single.percentOff, {'silver': 25});
      expect(_saved.single.hours, isNull);
      expect(_saved.single.membersOnly, isFalse);
      expect(find.textContaining('(optional)'), findsNothing);

      // A length of time is picked, and goes as hours.
      final early = find.byKey(const ValueKey('membership-rules-early-access'));
      await ensureCentered(tester, early);
      await tester.tap(early);
      await pumpFeatureUi(tester);
      await tester.ensureVisible(find.text('2 days'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('2 days'));
      await pumpFeatureUi(tester);
      await save(tester);
      expect(_saved, hasLength(2));
      expect(_saved.last.hours, 48);
    },
  );

  testWidgets('rules that did not load name themselves and can be read again', (
    tester,
  ) async {
    _unreadable = true;
    await pumpEventsTestApp(
      tester,
      const CatchRoot(
        child: CatchScreen(
          body: CatchPageBody.sections([
            HostedEventMembershipRulesSection(eventId: 'event-1'),
          ]),
        ),
      ),
      overrides: [
        hostEventMembershipRulesControllerProvider(
          'event-1',
        ).overrideWith(_Rules.new),
      ],
    );
    await pumpFeatureUi(tester);
    expect(find.text('Memberships'), findsOneWidget);
    _unreadable = false;
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(percent('gold'), findsOneWidget);
  });
}
