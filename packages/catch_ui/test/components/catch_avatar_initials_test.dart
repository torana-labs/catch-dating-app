import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('initials take the display voice where they reach 24px', (
    tester,
  ) async {
    Future<TextStyle> initials(CatchAvatarSize size) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: Center(
            child: CatchAvatar.system(size: size, name: 'Cove Runners'),
          ),
        ),
      );
      return tester.widget<Text>(find.text('CR')).style!;
    }

    final small = await initials(CatchAvatarSize.sm);
    final large = await initials(CatchAvatarSize.xl);
    expect(large.fontSize, greaterThanOrEqualTo(24));
    expect(large.fontFamily, isNot(small.fontFamily));
    expect(large.fontWeight, const FontWeight(760));
  });
}
