import 'package:catch_dating_app/pages/chat/widgets/message_bubble.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders message text and formatted time', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: MessageBubble(
            text: 'Morning event?',
            isMe: true,
            sentAt: DateTime(2026, 4, 23, 9, 5),
          ),
        ),
      ),
    );

    expect(find.byType(CatchTimestampedMessageText), findsOneWidget);

    expect(find.text('Morning event?'), findsOneWidget);
    expect(find.text('9:05 AM'), findsOneWidget);
  });

  testWidgets('keeps timestamp inline when the final line has room', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: 390,
            child: MessageBubble(
              text: 'Coffee?',
              isMe: true,
              sentAt: DateTime(2026, 4, 23, 9, 5),
            ),
          ),
        ),
      ),
    );

    final messageRect = tester.getRect(find.text('Coffee?'));
    final timestampRect = tester.getRect(find.text('9:05 AM'));

    expect(timestampRect.top, lessThan(messageRect.bottom));
    expect(timestampRect.bottom, greaterThan(messageRect.top));
  });

  testWidgets('right-aligns stacked timestamp for incoming messages', (
    tester,
  ) async {
    const message =
        'This is long enough that the timestamp needs its own line inside the bubble.';

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: 260,
            child: MessageBubble(
              text: message,
              isMe: false,
              sentAt: DateTime(2026, 4, 23, 9, 5),
            ),
          ),
        ),
      ),
    );

    final messageRight = tester.getTopRight(find.text(message)).dx;
    final timestampRight = tester.getTopRight(find.text('9:05 AM')).dx;

    expect(timestampRight, closeTo(messageRight, 1));
  });

  testWidgets('a later bubble in a group continues the first', (tester) async {
    Future<CatchChatBubble> bubble({required bool first}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: MessageBubble(
              text: 'Morning event?',
              isMe: true,
              sentAt: DateTime(2026, 4, 23, 9, 5),
              isFirstInGroup: first,
            ),
          ),
        ),
      );
      return tester.widget<CatchChatBubble>(find.byType(CatchChatBubble));
    }

    expect((await bubble(first: true)).continued, isFalse);
    expect((await bubble(first: false)).continued, isTrue);
  });
}
