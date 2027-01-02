import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/messages/event_message_preference_section.dart';
import 'package:catch_pages/event/messages/event_message_preferences_navigation_section.dart';
import 'package:catch_pages/event/messages/event_message_preferences_sheet.dart';
import 'package:catch_pages/event/messages/event_message_sender_section.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_workspace/event_success/event_message_preferences_use_cases.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    for (final (name, builder, type) in <(String, WidgetBuilder, Type)>[
      (
        'event detail entry',
        eventMessagePreferencesNavigation,
        EventMessagePreferencesNavigationSection,
      ),
      (
        'message preferences sheet',
        eventMessagePreferencesSheet,
        EventMessagePreferencesSheet,
      ),
      (
        'sender permission',
        eventMessageSenderSection,
        EventMessageSenderSection,
      ),
      (
        'permission facts',
        eventMessagePreferenceSection,
        EventMessagePreferenceSection,
      ),
    ]) {
      testWidgets('$name preview mounts at text scale $scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(520, 2000);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scale),
                  disableAnimations: true,
                ),
                child: Builder(builder: builder),
              ),
            ),
          ),
        );
        await pumpFeatureUi(tester);
        expect(tester.takeException(), isNull);
        expect(find.byType(type), findsOneWidget);
        if (type != EventMessageSenderSection) return;
        // The row says where it stands, and its sheet is where that changes.
        await tester.tap(find.byType(CatchLinkRow));
        await pumpFeatureUi(tester);
        expect(find.byType(CatchSheet), findsOneWidget);
        expect(
          find.text('Allow service updates for this event.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
