import 'dart:convert';

import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(body: Center(child: child)),
);

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

void main() {
  testWidgets('an avatar with an edit label is one button that wears a '
      'plus until it has a picture', (tester) async {
    final semantics = tester.ensureSemantics();
    var edits = 0;
    await tester.pumpWidget(
      _host(
        CatchAvatar.system(
          size: CatchAvatarSize.lg,
          name: 'Lantern Lane Social',
          editLabel: 'Add a logo',
          onEdit: () => edits += 1,
        ),
      ),
    );

    expect(
      tester.getSemantics(find.bySemanticsLabel('Add a logo')),
      isSemantics(
        label: 'Add a logo',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
      ),
    );
    expect(find.byIcon(CatchIcons.add), findsOneWidget);
    await tester.tap(find.byType(CatchAvatar));
    expect(edits, 1);
    semantics.dispose();
  });

  testWidgets('it cannot be tapped while the picture cannot change', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        CatchAvatar.system(
          size: CatchAvatarSize.lg,
          name: 'Lantern Lane Social',
          editLabel: 'Change logo',
        ),
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Change logo')),
      isSemantics(
        label: 'Change logo',
        isButton: true,
        isEnabled: false,
        hasEnabledState: true,
        hasTapAction: false,
      ),
    );
    semantics.dispose();
  });

  testWidgets('a picked picture shows before it is uploaded, and a plain '
      'avatar has no pencil', (tester) async {
    await tester.pumpWidget(
      _host(
        CatchAvatar.system(
          size: CatchAvatarSize.lg,
          name: 'Lantern Lane Social',
          imageBytes: _pixel,
        ),
      ),
    );
    expect(
      tester.widget<Image>(find.byType(Image)).image,
      isA<MemoryImage>().having((image) => image.bytes, 'bytes', _pixel),
    );
    expect(find.byIcon(CatchIcons.edit), findsNothing);
  });

  testWidgets('with a picture it wears a pencil', (tester) async {
    await tester.pumpWidget(
      _host(
        CatchAvatar.system(
          size: CatchAvatarSize.lg,
          name: 'Lantern Lane Social',
          imageBytes: _pixel,
          editLabel: 'Change logo',
          onEdit: () {},
        ),
      ),
    );
    expect(find.byIcon(CatchIcons.edit), findsOneWidget);
    expect(find.byIcon(CatchIcons.add), findsNothing);
  });
}
