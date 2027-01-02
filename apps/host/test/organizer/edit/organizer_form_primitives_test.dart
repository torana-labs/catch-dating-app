import 'package:catch_events/domain/event_policy_defaults.dart';
import 'package:catch_host_app/create/widgets/event_age_range_field.dart';
import 'package:catch_host_app/organizer/edit/organizer_host_defaults_step.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.tap(_key(key));
  await tester.pump();
}

/// Picks how people get in from its list.
Future<void> _admit(WidgetTester tester, String way) async {
  await _tap(tester, 'organizer-default-admission');
  await pumpFeatureUi(tester);
  await tester.tap(
    find.descendant(
      of: find.byWidgetPredicate((widget) => widget is CatchMenuRow),
      matching: find.text(way),
    ),
  );
  await pumpFeatureUi(tester);
}

/// Types into a box and leaves it.
Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.ensureVisible(_key(key));
  await tester.enterText(_key(key), text);
  await tester.pump();
  FocusManager.instance.primaryFocus!.unfocus();
  await tester.pump();
  await tester.pump();
}

void main() {
  late EventPolicyDefaults defaults;

  Future<void> pump(WidgetTester tester) {
    defaults = const EventPolicyDefaults();
    return tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: SingleChildScrollView(
              child: OrganizerPolicyDefaultsCard(
                defaults: defaults,
                currencyCode: 'INR',
                activityKind: ActivityKind.socialRun,
                onActivityChanged: (_) {},
                onChanged: (update) =>
                    setState(() => defaults = update(defaults)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('it shows the activity, how people get in and ages', (
    tester,
  ) async {
    await pump(tester);
    expect(
      find.descendant(
        of: find.byType(CatchChoiceField<ActivityKind>),
        matching: find.text('Social run'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('organizer-default-admission'),
        matching: find.text('Open'),
      ),
      findsOneWidget,
    );
    expect(find.byType(EventAgeRangeField), findsOneWidget);
  });

  testWidgets('separate caps belong to open events, and a typed one is saved '
      'once its box is left', (tester) async {
    await pump(tester);
    expect(_key('policy-max-men'), findsNothing);
    await _tap(tester, 'policy-separate-caps');
    expect(
      defaults.admissionPreset,
      EventAdmissionDefaultPreset.fixedCohortCaps,
    );

    // Open is still the way in, and picking it again keeps the caps.
    await _admit(tester, 'Open');
    expect(
      defaults.admissionPreset,
      EventAdmissionDefaultPreset.fixedCohortCaps,
    );

    await _type(tester, 'policy-max-men', '12');
    await _type(tester, 'policy-max-women', '0');
    expect(defaults.maxMen, 12);
    expect(defaults.maxWomen, isNull);
    expect(find.text('Min 1'), findsOneWidget);
    await _type(tester, 'policy-max-women', '14');
    expect(defaults.maxWomen, 14);
    expect(find.text('Min 1'), findsNothing);
    await _type(tester, 'policy-max-men', '');
    expect(defaults.maxMen, isNull);

    await _admit(tester, 'Invite only');
    expect(_key('policy-separate-caps'), findsNothing);
    expect(_key('policy-max-women'), findsNothing);
  });

  testWidgets('demand pricing starts with amounts, which can’t be emptied', (
    tester,
  ) async {
    await pump(tester);
    expect(_key('policy-demand-pricing'), findsNothing);
    await _admit(tester, 'Balanced singles');
    await _tap(tester, 'policy-demand-pricing');
    expect(defaults.dynamicPricingEnabled, isTrue);
    expect(defaults.dynamicPricingStepInPaise, 25000);
    expect(defaults.dynamicPricingMaxInPaise, 150000);

    await _type(tester, 'policy-demand-step', '');
    expect(find.text('Required'), findsOneWidget);
    expect(defaults.dynamicPricingStepInPaise, 25000);
    await _type(tester, 'policy-demand-step', '300');
    await _type(tester, 'policy-demand-max', '900');
    expect(defaults.dynamicPricingStepInPaise, 30000);
    expect(defaults.dynamicPricingMaxInPaise, 90000);

    await _admit(tester, 'Open');
    expect(defaults.dynamicPricingEnabled, isFalse);
  });
}
