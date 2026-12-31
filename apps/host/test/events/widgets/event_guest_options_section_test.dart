import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/events/widgets/event_guest_options_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('only what the event can send is offered, and kept', (
    tester,
  ) async {
    Set<EventRunMessage>? messages;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CatchRoot(
          child: CatchScreen(
            body: CatchPageBody(
              child: HostEventGuestOptionsSection(
                offered: const {EventRunMessage.start, EventRunMessage.results},
                // Set before the event ran another way.
                messages: const {EventRunMessage.upNext, EventRunMessage.start},
                guestPhotos: false,
                onChanged: (next, {required guestPhotos}) => messages = next,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Tell them when they’re up next'), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('host-event-tell-results')),
        matching: find.byType(CatchToggleInput),
      ),
    );
    expect(messages, {EventRunMessage.start, EventRunMessage.results});
  });
}
