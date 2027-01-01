import 'package:catch_host_app/live/assistance/event_success_plan_text_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late StateSetter update;
  late String plan;

  Future<void> pump(WidgetTester tester, String wording) {
    plan = wording;
    return tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return EventSuccessPlanTextField(
                label: 'Goal',
                value: plan,
                limits: const CatchFieldLimits(maxLength: 80),
                onChanged: (text) => setState(() => plan = text.trim()),
              );
            },
          ),
        ),
      ),
    );
  }

  testWidgets('emptying a needed text letter by letter keeps its wording', (
    tester,
  ) async {
    await pump(tester, 'Welcome');
    for (final text in ['Welc', 'W', '']) {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
    }
    expect(plan, 'Welcome');
    expect(find.text('Welcome'), findsNothing);

    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    expect(find.text('Welcome'), findsOneWidget);
  });

  testWidgets('a late or failed save leaves what is being typed', (
    tester,
  ) async {
    await pump(tester, 'Welcome');
    await tester.enterText(find.byType(TextField), 'Welcome a');
    await tester.enterText(find.byType(TextField), 'Welcome all');
    update(() => plan = 'Welcome a');
    await tester.pump();
    expect(find.text('Welcome all'), findsOneWidget);
    update(() => plan = 'Welcome');
    await tester.pump();
    expect(find.text('Welcome all'), findsOneWidget);

    // Leaving the field tries once more.
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    expect(plan, 'Welcome all');

    // Another template is a change of its own.
    update(() => plan = 'Meet everyone');
    await tester.pump();
    expect(find.text('Meet everyone'), findsOneWidget);
  });
}
