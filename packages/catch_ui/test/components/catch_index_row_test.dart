import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: Scaffold(
      body: CatchRoot(theme: CatchThemeMode.day, child: child),
    ),
  ),
);

void _boxTests() {
  Widget row() => CatchIndexRow(
    title: 'Export people',
    onTap: () {},
    end: const CatchRowEnd.opens(),
  );

  Future<int> boxes(
    WidgetTester tester,
    CatchRegister register,
    Widget child,
  ) async {
    await _pump(tester, CatchRoot(register: register, child: child));
    return find.byType(CatchSectionSurface).evaluate().length;
  }

  testWidgets('a row on its own boxes itself, and only once, in both apps', (
    tester,
  ) async {
    for (final register in CatchRegister.values) {
      expect(await boxes(tester, register, row()), 1);
      expect(
        await boxes(
          tester,
          register,
          CatchSection(title: 'People', children: [row(), row()]),
        ),
        1,
      );
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}

void main() {
  _boxTests();
  _subtitleTests();
  _leadTests();

  testWidgets('a row action keeps its own button beside the row', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var reviewed = 0;
    var opened = 0;
    await _pump(
      tester,
      CatchIndexRow(
        title: '2 people want in',
        subtitle: 'Ishaan and Zoya asked to join tonight',
        marker: CatchIndexRowTone.warning,
        density: CatchIndexRowSize.roomy,
        onTap: () => opened += 1,
        end: CatchRowEnd.action(
          label: 'Review',
          onPressed: () => reviewed += 1,
        ),
      ),
    );
    expect(
      find.bySemanticsLabel(
        '2 people want in, Ishaan and Zoya asked to join tonight',
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(CatchButton),
        matching: find.text('Review'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Review'));
    expect(reviewed, 1);
    expect(opened, 0);
    await tester.tap(find.text('2 people want in'));
    expect(opened, 1);
    handle.dispose();
  });

  testWidgets('a system row pads by density and draws no line of its own', (
    tester,
  ) async {
    Widget row(CatchIndexRowSize density) => Column(
      children: [
        CatchIndexRow(
          key: const ValueKey('row'),
          title: 'Salt Air Social Run',
          density: density,
          onTap: null,
          end: CatchRowEnd.none(),
        ),
      ],
    );
    await _pump(tester, row(CatchIndexRowSize.compact));
    final compact = tester.getSize(find.byKey(const ValueKey('row'))).height;
    await _pump(tester, row(CatchIndexRowSize.roomy));
    final roomy = tester.getSize(find.byKey(const ValueKey('row'))).height;
    expect(roomy - compact, 8);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('row')),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).border != null,
        ),
      ),
      findsNothing,
    );
  });

  testWidgets('the date tile, status and meter read as one row', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      CatchIndexRow(
        title: 'Long Table Supper',
        meta: '8:00 PM · 14 of 14 booked',
        progress: const CatchIndexRowProgress(
          value: 14,
          max: 14,
          label: 'Booked',
        ),
        date: const CatchIndexRowDate(
          day: 'Wed',
          date: '4',
          format: CatchFormat.dinner,
        ),
        density: CatchIndexRowSize.regular,
        onTap: () {},
        end: CatchRowEnd.value('Full', tone: CatchIndexRowTone.success),
      ),
    );
    expect(
      find.bySemanticsLabel(
        'Long Table Supper, 8:00 PM · 14 of 14 booked, Full',
      ),
      findsOneWidget,
    );
    expect(find.text('Wed'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a row with no date keeps the tile, so the titles line up', (
    tester,
  ) async {
    await _pump(
      tester,
      Column(
        children: [
          for (final (title, date) in [
            (
              'Long Table Supper',
              const CatchIndexRowDate(day: 'Wed', date: '4'),
            ),
            ('Untitled event', CatchIndexRowDate.none(CatchIcons.edit)),
          ])
            CatchIndexRow(
              title: title,
              meta: 'Add a date',
              date: date,
              density: CatchIndexRowSize.regular,
              onTap: () {},
              end: const CatchRowEnd.opens(),
            ),
        ],
      ),
    );

    final supper = tester.getRect(
      find.widgetWithText(CatchIndexRow, 'Long Table Supper'),
    );
    final untitled = tester.getRect(
      find.widgetWithText(CatchIndexRow, 'Untitled event'),
    );
    expect(
      tester.getTopLeft(find.text('Untitled event')).dx,
      tester.getTopLeft(find.text('Long Table Supper')).dx,
    );
    expect(untitled.height, supper.height);
    final tile = tester.getRect(
      find
          .ancestor(
            of: find.byIcon(CatchIcons.edit),
            matching: find.byWidgetPredicate(
              (widget) => widget is ConstrainedBox || widget is Container,
            ),
          )
          .first,
    );
    expect(tester.getCenter(find.byIcon(CatchIcons.edit)).dx, tile.center.dx);
  });

  testWidgets('the system section draws lines between rows or its empty copy', (
    tester,
  ) async {
    Widget section(CatchSectionPlacement dividers, List<Widget> rows) =>
        CatchSection(
          title: 'This week',
          action: CatchSectionAction(label: 'All events', onPressed: () {}),
          dividers: dividers,
          empty: 'Nothing this week.',
          children: rows,
        );
    final rows = [
      for (final title in ['Run', 'Supper', 'Ladder'])
        CatchIndexRow(
          title: title,
          density: CatchIndexRowSize.regular,
          onTap: null,
          end: CatchRowEnd.none(),
        ),
    ];
    await _pump(tester, section(CatchSectionPlacement.between, rows));
    expect(find.byType(CatchDivider), findsNWidgets(2));
    await _pump(tester, section(CatchSectionPlacement.all, rows));
    expect(find.byType(CatchDivider), findsNWidgets(3));
    await _pump(tester, section(CatchSectionPlacement.none, rows));
    expect(find.byType(CatchDivider), findsNothing);
    await _pump(tester, section(CatchSectionPlacement.between, const []));
    expect(find.text('Nothing this week.'), findsOneWidget);
    expect(find.text('All events'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('the poster shows its counts and a +N for the rest', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchEventCard(
        format: CatchFormat.games,
        formatLabel: 'Trivia',
        when: 'Tonight · doors at 7:30',
        title: 'Tuesday Trivia Night',
        counts: [CatchMetricValue(value: '26', label: 'Booked')],
        people: [
          CatchPersonAvatarItem(name: 'Aanya Mehta'),
          CatchPersonAvatarItem(name: 'Kabir Rao'),
        ],
        peopleTotal: 26,
      ),
    );
    expect(find.text('Booked'), findsOneWidget);
    expect(find.text('+24'), findsOneWidget);
  });

  testWidgets('a download row reads its badge, value and chevron', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      CatchIndexRow(
        title: 'Guest list and check-ins',
        badge: const CatchIndexRowBadge(label: 'New'),
        icon: CatchIcons.download,
        density: CatchIndexRowSize.regular,
        onTap: () {},
        end: CatchRowEnd.value('CSV'),
      ),
    );
    expect(
      find.bySemanticsLabel('Guest list and check-ins, New, CSV'),
      findsOneWidget,
    );
    expect(find.byIcon(CatchIcons.disclosure), findsOneWidget);
    expect(find.byIcon(CatchIcons.download), findsOneWidget);
    handle.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a row with an action draws no chevron', (tester) async {
    await _pump(
      tester,
      CatchIndexRow(
        title: 'Dev Patel',
        density: CatchIndexRowSize.compact,
        onTap: () {},
        end: CatchRowEnd.action(label: 'Check in', onPressed: () {}),
      ),
    );
    expect(find.byIcon(CatchIcons.disclosure), findsNothing);
    expect(find.text('Check in'), findsOneWidget);
  });

  testWidgets('a plain fact has the quietest dot', (tester) async {
    await _pump(
      tester,
      const CatchIndexRow(
        title: 'Drinks reception',
        marker: CatchIndexRowTone.neutral,
        onTap: null,
        end: CatchRowEnd.none(),
      ),
    );
    final t = CatchTokens.of(tester.element(find.byType(CatchIndexRow)));
    final dots = tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(CatchIndexRow),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .where((decoration) => decoration.shape == BoxShape.circle);
    expect(dots.single.color, t.ink3);
  });

  testWidgets('a time leads the marker and a rank stands alone', (
    tester,
  ) async {
    await _pump(
      tester,
      const Column(
        children: [
          CatchIndexRow(
            title: 'Round two',
            time: '9:00',
            leading: CatchMarker(tone: CatchMarkerTone.format),
            density: CatchIndexRowSize.compact,
            onTap: null,
            end: CatchRowEnd.none(),
          ),
          CatchIndexRow(
            title: 'Quizzy Rascals',
            rank: 1,
            density: CatchIndexRowSize.compact,
            onTap: null,
            end: CatchRowEnd.value('41'),
          ),
        ],
      ),
    );
    expect(
      tester.getTopLeft(find.text('9:00')).dx,
      lessThan(tester.getTopLeft(find.byType(CatchMarker)).dx),
    );
    expect(find.text('1'), findsOneWidget);
    expect(find.text('41'), findsOneWidget);
  });

  testWidgets('a time stands beside the title and the rest runs full width', (
    tester,
  ) async {
    Widget step(String time, String title) => CatchIndexRow(
      title: title,
      time: time,
      subtitle: 'Guests see $title',
      density: CatchIndexRowSize.compact,
      onTap: null,
      end: const CatchRowEnd.none(),
    );
    await _pump(
      tester,
      Column(children: [step('7:30', 'Doors'), step('10:30', 'Last call')]),
    );
    final time = tester.getRect(find.text('7:30'));
    final title = tester.getRect(find.text('Doors'));
    expect(time.center.dy, closeTo(title.center.dy, 2));
    expect(time.right, lessThan(title.left));
    // A shorter time takes the same room, so the titles line up.
    expect(title.left, tester.getRect(find.text('Last call')).left);
    expect(tester.getRect(find.text('Guests see Doors')).left, time.left);
  });

  testWidgets('at large text a time stands over the title', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(
      tester,
      const CatchIndexRow(
        title: 'Teams find their tables',
        time: '7:30',
        density: CatchIndexRowSize.compact,
        onTap: null,
        end: CatchRowEnd.none(),
      ),
    );
    final time = tester.getRect(find.text('7:30'));
    final title = tester.getRect(find.text('Teams find their tables'));
    expect(time.bottom, lessThanOrEqualTo(title.top));
    expect(time.left, title.left);
  });

  testWidgets('at large text a badge moves under the title', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(
      tester,
      CatchIndexRow(
        title: 'Long Table Supper',
        subtitle: 'Sat 31 Oct',
        badge: const CatchIndexRowBadge(
          label: 'Refund needs review',
          tone: CatchBadgeTone.danger,
        ),
        density: CatchIndexRowSize.regular,
        onTap: () {},
        end: CatchRowEnd.value('₹1,800'),
      ),
    );
    expect(tester.takeException(), isNull);
    final title = tester.getTopLeft(find.text('Long Table Supper'));
    final badge = tester.getTopLeft(find.text('Refund needs review'));
    expect(badge.dy, greaterThan(title.dy));
  });
}

void _subtitleTests() {
  const subtitle = 'Lantern Lane · 22 Sep';
  Widget row() => CatchIndexRow(
    title: 'Join the Sunday run',
    subtitle: subtitle,
    density: CatchIndexRowSize.regular,
    onTap: () {},
    end: CatchRowEnd.opens(),
  );

  testWidgets('a system subtitle wraps to two lines, then an ellipsis', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _pump(tester, row());
    final text = tester.widget<Text>(find.text(subtitle));
    expect(text.maxLines, 2);
    expect(text.overflow, TextOverflow.ellipsis);
  });

  testWidgets('at large text a system subtitle wraps like the title', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester, row());
    expect(tester.takeException(), isNull);
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(subtitle), matching: find.byType(RichText)),
    );
    expect(tester.widget<Text>(find.text(subtitle)).maxLines, isNull);
    expect(paragraph.didExceedMaxLines, isFalse);
  });
}

void _leadTests() {
  Finder dot() => find.byWidgetPredicate(
    (widget) =>
        widget is SizedBox &&
        widget.key == null &&
        widget.width == CatchSpacing.micro10 &&
        widget.height == CatchSpacing.micro10,
  );

  testWidgets('at large text a marker sits on the title, not the whole copy', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(
      tester,
      CatchIndexRow(
        title: 'Waitlist',
        subtitle: 'Lantern Lane · 22 Sep',
        meta: 'Six people are waiting for a place on Saturday',
        marker: CatchIndexRowTone.warning,
        density: CatchIndexRowSize.regular,
        onTap: () {},
        end: CatchRowEnd.opens(),
      ),
    );
    expect(tester.takeException(), isNull);
    final title = tester.getRect(find.text('Waitlist'));
    final marker = tester.getRect(dot());
    expect(marker.center.dy, moreOrLessEquals(title.center.dy, epsilon: 1));
  });

  testWidgets('the date tile keeps each word whole at large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(
      tester,
      CatchIndexRow(
        title: 'A wedding in the hills',
        date: const CatchIndexRowDate(day: '2025', date: 'Sept'),
        onTap: () {},
        end: CatchRowEnd.opens(),
      ),
    );
    final month = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text('Sept'), matching: find.byType(RichText)),
    );
    expect(
      month.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 4),
      ),
      hasLength(1),
    );
    expect(tester.getRect(find.text('Sept')).width, lessThanOrEqualTo(56));
  });

  testWidgets('a one-line row stays centred beside its icon tile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _pump(
      tester,
      CatchIndexRow(
        title: 'Sign out',
        icon: CatchIcons.signOut,
        iconTone: CatchIndexRowTone.danger,
        density: CatchIndexRowSize.regular,
        onTap: () {},
        end: CatchRowEnd.opens(),
      ),
    );
    final title = tester.getRect(find.text('Sign out'));
    final tile = tester.getRect(find.byIcon(CatchIcons.signOut));
    expect(title.center.dy, moreOrLessEquals(tile.center.dy, epsilon: 1));
  });
}
