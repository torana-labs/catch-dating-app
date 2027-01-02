import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget row, {
  double width = 390,
  double textScale = 1,
}) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: CatchRoot(
          theme: CatchThemeMode.day,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: CatchSection(children: [row]),
            ),
          ),
        ),
      ),
    ),
  ),
);

final _chevron = find.byIcon(CatchIcons.disclosure);
final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

bool _isCut(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).didExceedMaxLines;

void main() {
  group('CatchLinkRow', () {
    testWidgets('opens on tap and ends in its value and a chevron', (
      tester,
    ) async {
      var opened = 0;
      await _pump(
        tester,
        CatchLinkRow(
          title: 'Refund policy',
          value: '24 hours',
          onTap: () => opened++,
        ),
      );
      await tester.tap(find.byType(CatchLinkRow));
      expect(opened, 1);
      expect(_chevron, findsOneWidget);
      expect(
        tester.getCenter(find.text('24 hours')).dx,
        lessThan(tester.getCenter(_chevron).dx),
      );
    }, variant: _iOS);

    testWidgets('keeps its chevron while it cannot open', (tester) async {
      await _pump(tester, const CatchLinkRow(title: 'Terms', onTap: null));
      expect(_chevron, findsOneWidget);
    }, variant: _iOS);

    testWidgets('a value stays where it is while the row cannot open', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      Future<Offset> valueAt(VoidCallback? onTap) async {
        await _pump(
          tester,
          CatchLinkRow(title: 'Refund policy', value: '24 hours', onTap: onTap),
        );
        expect(_chevron, findsOneWidget);
        return tester.getTopLeft(find.text('24 hours'));
      }

      final open = await valueAt(() {});
      expect(await valueAt(null), open);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Refund policy, 24 hours')),
        isSemantics(
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
          isFocusable: false,
        ),
      );
      handle.dispose();
    }, variant: _iOS);

    testWidgets('shows a spinner in place of value and chevron while busy', (
      tester,
    ) async {
      await _pump(
        tester,
        const CatchLinkRow(
          title: 'Terms',
          value: 'New',
          busy: true,
          onTap: null,
        ),
      );
      expect(_chevron, findsNothing);
      expect(find.text('New'), findsNothing);
      expect(find.byType(CatchLoadingIndicator), findsOneWidget);
    }, variant: _iOS);

    testWidgets('only a destructive title is in the danger ink', (
      tester,
    ) async {
      Color? ink() => tester
          .renderObject<RenderParagraph>(find.text('Delete account'))
          .text
          .style
          ?.color;
      await _pump(tester, CatchLinkRow(title: 'Delete account', onTap: () {}));
      final plain = ink();
      await _pump(
        tester,
        CatchLinkRow(title: 'Delete account', destructive: true, onTap: () {}),
      );
      final danger = CatchTokens.of(
        tester.element(find.text('Delete account')),
      ).danger;
      expect(plain, isNot(danger));
      expect(ink(), danger);
    }, variant: _iOS);

    testWidgets('never cuts its title or its support text', (tester) async {
      const title =
          'The messages about events you have booked, asked about or saved';
      const support =
          'Choose which messages reach you, who may send them, how often '
          'they come, and what happens to the ones you have already had.';
      await _pump(
        tester,
        CatchLinkRow(title: title, support: support, onTap: () {}),
        width: 280,
        textScale: 1.3,
      );
      expect(_isCut(tester, title), isFalse);
      expect(_isCut(tester, support), isFalse);
    });
  });

  group('CatchSettingRow', () {
    testWidgets('flips from the switch or anywhere on the row', (tester) async {
      final changes = <bool>[];
      await _pump(
        tester,
        CatchSettingRow(
          title: 'Event reminders',
          value: false,
          onChanged: changes.add,
        ),
      );
      await tester.tap(find.text('Event reminders'));
      await tester.tap(find.byType(CatchToggleInput));
      expect(changes, [true, true]);
      expect(_chevron, findsNothing);
    }, variant: _iOS);

    testWidgets('keeps its look and drops taps while it saves', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        CatchSettingRow(
          title: 'Reminders',
          semanticLabel: 'Event reminders by email',
          value: true,
          busy: true,
          onChanged: (_) => fail('a change was still being saved'),
        ),
      );
      await tester.tap(find.text('Reminders'));
      await tester.tap(find.byType(CatchToggleInput));
      final toggle = tester.widget<CatchToggleInput>(
        find.byType(CatchToggleInput),
      );
      expect(toggle.onChanged, isNotNull, reason: 'it does not fade');
      expect(find.bySemanticsLabel('Event reminders by email'), findsWidgets);
      handle.dispose();
    }, variant: _iOS);

    testWidgets('does nothing while it is locked', (tester) async {
      await _pump(
        tester,
        const CatchSettingRow(
          title: 'Event reminders',
          value: true,
          onChanged: null,
        ),
      );
      await tester.tap(find.text('Event reminders'));
      final toggle = tester.widget<CatchToggleInput>(
        find.byType(CatchToggleInput),
      );
      expect(toggle.onChanged, isNull);
      expect(toggle.value, isTrue);
    });
  });

  group('CatchFactRow', () {
    const address = '14 Lantern Lane, Old Mill Quarter, Riverside, 400050';

    testWidgets('puts a short value at the end of the label\'s line', (
      tester,
    ) async {
      await _pump(tester, const CatchFactRow(label: 'Paid', value: '₹500'));
      expect(
        tester.getCenter(find.text('₹500')).dy,
        moreOrLessEquals(tester.getCenter(find.text('Paid')).dy, epsilon: 1),
      );
      expect(
        tester.getTopLeft(find.text('₹500')).dx,
        greaterThan(tester.getTopRight(find.text('Paid')).dx),
      );
      expect(_chevron, findsNothing);
    }, variant: TargetPlatformVariant.mobile());

    testWidgets('lines up with the link rows it stands among', (tester) async {
      await _pump(
        tester,
        CatchSection(
          children: [
            CatchLinkRow(
              icon: CatchIcons.location,
              title: 'Mill hall',
              support: 'Side door',
              onTap: () {},
            ),
            CatchFactRow(
              icon: CatchIcons.event,
              label: 'Thu 13 Jun',
              value: null,
              support: '7:30 PM',
            ),
          ],
        ),
      );
      for (final (link, fact) in [
        ('Mill hall', 'Thu 13 Jun'),
        ('Side door', '7:30 PM'),
      ]) {
        expect(
          tester.getTopLeft(find.text(fact)).dx,
          tester.getTopLeft(find.text(link)).dx,
        );
      }
    });

    testWidgets('puts a long value under the label and never cuts it', (
      tester,
    ) async {
      for (final (width, scale) in [(390.0, 1.0), (280.0, 1.3), (320.0, 2.0)]) {
        await _pump(
          tester,
          const CatchFactRow(label: 'Address', value: address),
          width: width,
          textScale: scale,
        );
        expect(
          tester.getTopLeft(find.text(address)).dy,
          greaterThanOrEqualTo(tester.getBottomLeft(find.text('Address')).dy),
        );
        expect(
          tester.getTopLeft(find.text(address)).dx,
          tester.getTopLeft(find.text('Address')).dx,
        );
        expect(_isCut(tester, address), isFalse, reason: '$width at $scale');
      }
    }, variant: TargetPlatformVariant.mobile());

    testWidgets('reads as one label and value, and is not a button', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      for (final value in ['₹500', address]) {
        await _pump(tester, CatchFactRow(label: 'Fact', value: value));
        expect(
          tester.getSemantics(find.bySemanticsLabel('Fact, $value')),
          isNot(isSemantics(isButton: true)),
        );
      }
      handle.dispose();
    });

    testWidgets('one action acts in place, beside a value that is not cut', (
      tester,
    ) async {
      var copied = 0;
      await _pump(
        tester,
        CatchFactRow(
          label: 'Address',
          value: address,
          action: CatchRowEndAction(label: 'Copy', onPressed: () => copied++),
        ),
      );
      await tester.tap(find.text(address));
      expect(copied, 0);
      await tester.tap(find.text('Copy'));
      expect(copied, 1);
      expect(_isCut(tester, address), isFalse);
      expect(
        tester.getTopLeft(find.text('Copy')).dx,
        greaterThan(tester.getTopRight(find.text(address)).dx),
      );
    }, variant: _iOS);

    testWidgets('shows the label alone while the value is not known', (
      tester,
    ) async {
      await _pump(tester, const CatchFactRow(label: 'Paid', value: null));
      expect(find.text('Paid'), findsOneWidget);
    });
  });

  testWidgets('a link row says its badge to a screen reader too', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final onTap in [() {}, null]) {
      await _pump(
        tester,
        CatchLinkRow(
          title: 'Court 2',
          badge: const CatchIndexRowBadge(label: '6 min over'),
          value: '4',
          onTap: onTap,
        ),
      );
      expect(find.text('6 min over'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Court 2.*6 min over')),
        findsOneWidget,
      );
    }
    handle.dispose();
  });

  testWidgets('a fact keeps its value, and a note under it is never cut', (
    tester,
  ) async {
    const note =
        'In full until a day before it starts, and after that only when the '
        'host cancels or moves it to a day that does not suit you any more.';
    await _pump(
      tester,
      CatchFactRow(
        icon: CatchIcons.payment,
        label: 'Refunds',
        value: '24 hours',
        support: note,
      ),
    );
    expect(_isCut(tester, note), isFalse);
    // A value that needs the line under the label comes before the note.
    const address = '14 Lantern Lane, Old Mill Quarter, Riverside, 400050';
    await _pump(
      tester,
      const CatchFactRow(label: 'Where', value: address, support: 'Gate 2'),
    );
    expect(
      tester.getTopLeft(find.text(address)).dy,
      lessThan(tester.getTopLeft(find.text('Gate 2')).dy),
    );
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('a count row that works is not read out as disabled', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      CatchCountRow(
        title: 'The Lanterns',
        value: 0,
        min: 0,
        decreaseSemanticLabel: 'Take a point',
        increaseSemanticLabel: 'Give a point',
        onChanged: (_) {},
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('The Lanterns')),
      isSemantics(hasEnabledState: false),
    );
    handle.dispose();
  });
}
