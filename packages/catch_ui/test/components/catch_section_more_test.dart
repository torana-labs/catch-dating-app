import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The last row of a list that has more: in the list's own box, in line with
/// its rows, and quiet while it loads.
void main() {
  Future<void> pump(
    WidgetTester tester, {
    required CatchSectionMore? more,
    List<String> rows = const ['Asha', 'Kabir'],
    CatchSectionPlacement dividers = CatchSectionPlacement.between,
    double textScale = 1,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: SingleChildScrollView(
          child: CatchPageBody.screen(
            child: CatchSection(
              title: 'Guests',
              empty: 'No one yet.',
              dividers: dividers,
              more: more,
              children: [
                for (final row in rows)
                  CatchIndexRow(
                    title: row,
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('ends the list in its box, in line with the rows', (
    tester,
  ) async {
    var taps = 0;
    await pump(
      tester,
      more: CatchSectionMore(label: 'Show 12 more', onPressed: () => taps++),
    );
    expect(find.byType(CatchSurface), findsOneWidget);
    final box = tester.getRect(find.byType(CatchSurface));
    final label = tester.getRect(find.text('Show 12 more'));
    expect(label.left, tester.getTopLeft(find.text('Asha')).dx);
    expect(label.top, greaterThan(tester.getRect(find.text('Kabir')).bottom));
    expect(label.bottom, lessThan(box.bottom));
    // A line parts it from the last row, as it parts the rows.
    expect(find.byType(CatchDivider), findsNWidgets(2));

    // The whole row is the target.
    await tester.tapAt(Offset(box.right - CatchSpacing.s5, label.center.dy));
    expect(taps, 1);
    expect(
      tester
          .getSize(
            find.ancestor(
              of: find.text('Show 12 more'),
              matching: find.byType(CatchRowPressSurface),
            ),
          )
          .height,
      greaterThanOrEqualTo(44),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('loading shows a spinner and takes no second tap', (
    tester,
  ) async {
    var taps = 0;
    await pump(
      tester,
      more: CatchSectionMore(label: 'Show more', onPressed: () {}),
    );
    final before = tester.getSize(find.byType(CatchSection));
    await pump(
      tester,
      more: CatchSectionMore(
        label: 'Show more',
        status: CatchButtonStatus.loading,
        onPressed: () => taps++,
      ),
    );
    expect(find.byType(CatchLoadingIndicator), findsOneWidget);
    // The list keeps its height while it waits.
    expect(tester.getSize(find.byType(CatchSection)), before);
    await tester.tapAt(tester.getCenter(find.text('Show more')));
    expect(taps, 0);
  });

  testWidgets('a failure says so over what to try, in one label', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(
      tester,
      more: CatchSectionMore(
        label: 'Try again',
        error: 'Couldn’t load more.',
        onPressed: () {},
      ),
    );
    expect(
      tester.getRect(find.text('Couldn’t load more.')).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('Try again')).top),
    );
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Couldn’t load more., Try again'),
      ),
      isSemantics(isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('separate cards leave it a box of its own', (tester) async {
    await pump(
      tester,
      dividers: CatchSectionPlacement.spaced,
      more: CatchSectionMore(label: 'Show more', onPressed: () {}),
    );
    expect(find.byType(CatchSurface), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('it follows the empty line, but loads and fails alone', (
    tester,
  ) async {
    await pump(
      tester,
      rows: const [],
      more: CatchSectionMore(label: 'Show more', onPressed: () {}),
    );
    expect(
      tester.getRect(find.text('No one yet.')).bottom,
      lessThan(tester.getRect(find.text('Show more')).top),
    );
    await pump(
      tester,
      rows: const [],
      more: CatchSectionMore(
        label: 'Try again',
        error: 'Couldn’t load more.',
        onPressed: () {},
      ),
    );
    expect(find.text('No one yet.'), findsNothing);
    expect(find.text('Couldn’t load more.'), findsOneWidget);
    await pump(
      tester,
      rows: const [],
      more: CatchSectionMore(
        label: 'Show more',
        status: CatchButtonStatus.loading,
        onPressed: () {},
      ),
    );
    expect(find.text('No one yet.'), findsNothing);
    await pump(tester, rows: const [], more: null);
    expect(find.text('No one yet.'), findsOneWidget);
  });

  testWidgets(
    'large text wraps and fits',
    (tester) async {
      await pump(
        tester,
        textScale: 2,
        more: CatchSectionMore(
          label: 'Show the other 128 guests',
          status: CatchButtonStatus.loading,
          onPressed: () {},
        ),
      );
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );
}
