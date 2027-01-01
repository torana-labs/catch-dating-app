import 'package:catch_host_app/programs/planner/assistant_settings/program_assistant_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/programs/planner_whatsapp_fixtures.dart';
import '../planner_test_pump.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  test('a change sends only the fields it names', () {
    expect(
      const ProgramAssistantSettingsChange(
        enabled: false,
        languages: [ProgramAssistantLanguage.hi],
      ).toJson(),
      {
        'enabled': false,
        'languages': ['hi'],
      },
    );
    expect(
      plannerAssistantSettings.sender?.verifiedName,
      'Aditi and Kabir’s wedding',
    );
    expect(plannerAssistantSettings.staff, hasLength(2));
  });

  testWidgets('a change that was not saved says so under its own rows', (
    tester,
  ) async {
    Future<void> pump(List<ProgramAssistantSettingsChange> failed) =>
        pumpPlannerBody(
          tester,
          HostProgramAssistantBody(
            status: HostProgramStatus.ready,
            settings: plannerAssistantSettings,
            failed: failed,
            onChange: (_) {},
            onRetry: () {},
            onSavedReplies: () {},
            onTry: (_) {},
          ),
        );
    final said = find.text('That setting wasn’t saved. Try again.');
    await pump(const []);
    expect(said, findsNothing);
    await pump(const [ProgramAssistantSettingsChange(enabled: false)]);
    expect(
      tester.getTopLeft(said).dy,
      lessThan(tester.getTopLeft(find.text('+91 98765 01234')).dy),
    );
    await pump(const [ProgramAssistantSettingsChange(languages: [])]);
    expect(
      tester.getTopLeft(said).dy,
      greaterThan(
        tester.getTopLeft(find.text('It answers in these languages')).dy,
      ),
    );
  });

  testWidgets('the settings show the number and save each change', (
    tester,
  ) async {
    final changes = <ProgramAssistantSettingsChange>[];
    await pumpPlannerBody(
      tester,
      HostProgramAssistantBody(
        status: HostProgramStatus.ready,
        settings: plannerAssistantSettings,
        onChange: changes.add,
        onRetry: () {},
        onSavedReplies: () {},
        onTry: (_) {},
      ),
    );
    expect(find.text('+91 98765 01234'), findsOneWidget);
    expect(
      find.text('Connected\nShows as “Aditi and Kabir’s wedding”'),
      findsOneWidget,
    );
    expect(find.text('Meher Shah'), findsOneWidget);
    expect(find.text('Share another guest’s details'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('host-programme-assistant-on')),
    );
    expect(changes.last.enabled, isFalse);
    await tester.ensureVisible(find.text('An hour'));
    await tester.tap(find.text('An hour'));
    expect(changes.last.replyWithin, ProgramAssistantReplyWithin.hour);
    final gujarati = find.byKey(
      const ValueKey<String>('host-programme-assistant-language-gu'),
    );
    await tester.ensureVisible(gujarati);
    await tester.tap(gujarati);
    expect(changes.last.languages, [
      ProgramAssistantLanguage.en,
      ProgramAssistantLanguage.hi,
      ProgramAssistantLanguage.gu,
    ]);
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('host-programme-assistant-topic-rsvp')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('host-programme-assistant-topic-rsvp')),
    );
    expect(changes.last.answerTopics, contains(ProgramAssistantTopic.rsvp));
  });
}
