import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, CatchSettingsBody body) =>
    tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: CatchRoot(
          child: Material(child: SingleChildScrollView(child: body)),
        ),
      ),
    );

CatchLinkRow _delete({VoidCallback? onTap}) =>
    CatchLinkRow(title: 'Delete account', destructive: true, onTap: onTap);

void main() {
  testWidgets('groups are sections, an empty one is not drawn, and the way '
      'out comes last', (tester) async {
    var left = 0;
    await _pump(
      tester,
      CatchSettingsBody(
        groups: [
          const CatchSettingsGroup(title: 'Alerts', rows: []),
          const CatchSettingsGroup(
            title: 'You',
            rows: [CatchFactRow(label: 'Phone', value: '+91 98700 00001')],
          ),
          CatchSettingsGroup(
            title: 'Account',
            rows: [_delete(onTap: () {})],
          ),
        ],
        leave: CatchSettingsLeave(
          label: 'Sign out',
          onPressed: () => left += 1,
        ),
      ),
    );
    expect(find.text('Alerts'), findsNothing);
    expect(find.byType(CatchSection), findsNWidgets(2));
    final out = find.widgetWithText(CatchButton, 'Sign out');
    expect(
      tester.getTopLeft(out).dy,
      greaterThan(tester.getBottomLeft(find.text('Delete account')).dy),
    );
    await tester.tap(out);
    expect(left, 1);
  });

  testWidgets('what failed stands over its row, and over the way out', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchSettingsBody(
        groups: [
          CatchSettingsGroup(
            title: 'Account',
            rows: [
              CatchNotice.inline(
                body: 'Not deleted.',
                tone: CatchNoticeTone.danger,
              ),
              _delete(onTap: () {}),
            ],
          ),
        ],
        leave: CatchSettingsLeave(
          label: 'Sign out',
          error: 'Still signed in.',
          onPressed: () {},
        ),
      ),
    );
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Not deleted.'), lessThan(top('Delete account')));
    expect(top('Delete account'), lessThan(top('Still signed in.')));
    expect(top('Still signed in.'), lessThan(top('Sign out')));
  });

  testWidgets('leaving loads its button, and the version ends the page', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchSettingsBody(
        groups: [
          CatchSettingsGroup(
            title: 'You',
            rows: [CatchFactRow(label: 'Phone', value: '+91 98700 00001')],
          ),
        ],
        leave: CatchSettingsLeave(
          label: 'Sign out',
          busy: true,
          onPressed: null,
        ),
        footnote: 'Version 1.0.1',
      ),
    );
    final button = tester.widget<CatchButton>(find.byType(CatchButton));
    expect(button.status, CatchButtonStatus.loading);
    expect(
      tester.getTopLeft(find.text('Version 1.0.1')).dy,
      greaterThan(tester.getBottomLeft(find.byType(CatchButton)).dy),
    );
  });

  testWidgets('a row that deletes must be the last of its group', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchSettingsBody(
        groups: [
          CatchSettingsGroup(
            title: 'Account',
            rows: [
              _delete(onTap: () {}),
              const CatchFactRow(label: 'Phone', value: '1'),
            ],
          ),
        ],
      ),
    );
    expect(tester.takeException(), isAssertionError);
  });

  testWidgets('on a wide window it keeps to the reading width', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(
      tester,
      CatchSettingsBody(
        groups: [
          CatchSettingsGroup(
            title: 'Account',
            rows: [_delete(onTap: () {})],
          ),
        ],
      ),
    );
    expect(tester.getSize(find.byType(CatchSection)).width, 600);
  });
}
