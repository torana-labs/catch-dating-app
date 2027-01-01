import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_commands_row.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('only the press that ran shows that it is at work', (
    tester,
  ) async {
    late StateSetter update;
    var busy = false;
    var runs = 0;
    Widget row(String id, VoidCallback onPressed) =>
        EventRehearsalCommandsRow(
          busy: busy,
          commands: [
            (
              id: id,
              label: id,
              variant: CatchButtonVariant.secondary,
              onPressed: onPressed,
            ),
          ],
        );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return Column(
                children: [
                  row('Replace link', () {}),
                  row('Next', () {
                    runs++;
                    setState(() => busy = true);
                  }),
                ],
              );
            },
          ),
        ),
      ),
    );
    CatchButtonStatus status(String id) =>
        tester.widget<CatchButton>(find.byKey(ValueKey(id))).status;

    // Cancelled in its dialog, so nothing ran.
    await tester.tap(find.text('Replace link'));
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(status('Next'), CatchButtonStatus.loading);
    expect(status('Replace link'), CatchButtonStatus.idle);

    await tester.tap(find.byKey(const ValueKey('Next')));
    expect(runs, 1);
    update(() => busy = false);
    await tester.pump();
    expect(status('Next'), CatchButtonStatus.idle);
  });
}
