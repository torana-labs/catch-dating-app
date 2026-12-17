import 'package:catch_dating_app/pages/chat/widgets/chat_input.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  CatchIconAction action(WidgetTester tester, String tooltip) =>
      tester.widget<CatchIconAction>(
        find.ancestor(
          of: findByTooltip(tooltip),
          matching: find.byType(CatchIconAction),
        ),
      );

  testWidgets('draws the system composer with the image action', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await _pumpComposer(tester, controller: controller);

    expect(find.byType(CatchComposerInput), findsOneWidget);
    expect(find.byKey(ChatInput.fieldLaneKey), findsOneWidget);
    expect(find.byKey(ChatInput.imageButtonKey), findsOneWidget);
    expect(findByTooltip('Send an image'), findsOneWidget);
    expect(findByTooltip('Send message'), findsOneWidget);
    expect(find.text('Message...'), findsOneWidget);
  });

  testWidgets('derives sendability from the trimmed draft and keeps it', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var sends = 0;

    await _pumpComposer(tester, controller: controller, onSend: () => sends++);

    expect(
      action(tester, 'Send message').status,
      CatchIconActionStatus.disabled,
    );
    await tester.tap(findByTooltip('Send message'));
    expect(sends, 0);

    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(
      action(tester, 'Send message').status,
      CatchIconActionStatus.disabled,
    );

    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.pump();
    expect(
      action(tester, 'Send message').status,
      CatchIconActionStatus.enabled,
    );
    await tester.tap(findByTooltip('Send message'));
    await tester.pump();
    expect(sends, 1);
    // The screen clears the draft once the send lands, so a failure keeps it.
    expect(controller.text, 'Hello');

    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(sends, 2);
  });

  testWidgets('pending actions leave the editor and peer action usable', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'Draft');
    addTearDown(controller.dispose);

    await _pumpComposer(tester, controller: controller, sending: true);

    expect(
      tester.widget<TextField>(find.byType(TextField)).enabled,
      isNot(false),
    );
    expect(action(tester, 'Send an image').onPressed, isNotNull);
    expect(action(tester, 'Sending message').onPressed, isNull);

    await _pumpComposer(tester, controller: controller, sendingImage: true);

    expect(
      tester.widget<TextField>(find.byType(TextField)).enabled,
      isNot(false),
    );
    expect(action(tester, 'Uploading image').onPressed, isNull);
    expect(action(tester, 'Send message').onPressed, isNotNull);
  });

  testWidgets('a closed chat shows why in place of the field', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await _pumpComposer(
      tester,
      controller: controller,
      disabledReason: 'This chat is read-only',
    );

    expect(find.text('This chat is read-only'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('caps the draft at the message contract', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await _pumpComposer(tester, controller: controller);

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.maxLength, isNotNull);
    await tester.enterText(
      find.byType(TextField),
      'x' * (field.maxLength! + 5),
    );
    expect(controller.text.length, field.maxLength);
  });
}

Future<void> _pumpComposer(
  WidgetTester tester, {
  required TextEditingController controller,
  bool sending = false,
  bool sendingImage = false,
  String? disabledReason,
  VoidCallback? onSend,
  VoidCallback? onSendImage,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: const MediaQueryData(
          size: Size(390, 844),
          padding: EdgeInsets.only(bottom: 34),
          viewPadding: EdgeInsets.only(bottom: 34),
        ),
        child: Scaffold(
          body: Column(
            children: [
              const Spacer(),
              ChatInput(
                controller: controller,
                sending: sending,
                sendingImage: sendingImage,
                disabledReason: disabledReason,
                onSend: onSend ?? () {},
                onSendImage: onSendImage ?? () {},
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 200));
}
