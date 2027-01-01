import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('every badge is one height, one text and no outline', (
    tester,
  ) async {
    final badges = <CatchBadge>[
      for (final tone in CatchBadgeTone.values)
        for (final emphasis in CatchBadgeEmphasis.values)
          CatchBadge(label: 'Ready soon', tone: tone, emphasis: emphasis),
      CatchBadge(label: 'Ready soon', icon: CatchIcons.show),
      const CatchBadge(label: 'Ready soon', dot: true),
      const CatchBadge(label: 'Ready soon', format: CatchFormat.run),
      const CatchBadge.live(label: 'Ready soon'),
    ];
    await tester.pumpWidget(_wrap(Wrap(children: badges)));

    for (final badge in badges) {
      final owner = find.byWidget(badge);
      final name = '${badge.tone.name} ${badge.emphasis.name}';
      expect(
        tester.getSize(owner).height,
        GeneratedCatchSizeTokens.badgeSm,
        reason: name,
      );
      // The caller's own case, in `label-badge`.
      final style = tester
          .widget<Text>(
            find.descendant(of: owner, matching: find.text('Ready soon')),
          )
          .style!;
      const role = GeneratedCatchTypeRoleTokens.labelBadge;
      expect(
        (style.fontSize, style.fontWeight),
        (role.fontSize, role.fontWeight),
        reason: name,
      );
      for (final box in tester.widgetList<DecoratedBox>(
        find.descendant(of: owner, matching: find.byType(DecoratedBox)),
      )) {
        expect((box.decoration as BoxDecoration).border, isNull, reason: name);
      }
    }
  });

  testWidgets('live badge owns its fill and dot recipe', (tester) async {
    await tester.pumpWidget(_wrap(const CatchBadge.live(label: 'Live now')));

    final badgeDecoration = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((widget) => widget.decoration)
        .whereType<BoxDecoration>()
        .firstWhere(
          (decoration) => decoration.color == CatchTokens.light.primary,
        );

    expect(badgeDecoration.color, CatchTokens.light.primary);
    expect(find.byType(CatchStatusIndicator), findsOneWidget);
    expect(find.text('Live now'), findsOneWidget);
  });

  testWidgets('a long badge ends in an ellipsis at large text', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 160,
          child: CatchBadge(label: 'Preview only', icon: CatchIcons.show),
        ),
        textScale: 2,
      ),
    );

    expect(
      tester.widget<Text>(find.text('Preview only')).overflow,
      TextOverflow.ellipsis,
    );
    expect(
      tester.getSize(find.byType(CatchBadge)).height,
      greaterThan(GeneratedCatchSizeTokens.badgeSm),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('count badge hides zero, clamps 99+, and preserves child size', (
    tester,
  ) async {
    const wrapperKey = ValueKey('count-wrapper');
    const zeroLabelKey = ValueKey('zero-label');
    await tester.pumpWidget(
      _wrap(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CatchCountBadge(count: 0, child: Icon(CatchIcons.notifications)),
            CatchCountBadge(
              key: wrapperKey,
              count: 99,
              child: Icon(CatchIcons.notifications),
            ),
            CatchCountBadge(count: 100, child: Icon(CatchIcons.notifications)),
            const CatchCountBadge.label(count: 7),
            const CatchCountBadge.label(key: zeroLabelKey, count: 0),
          ],
        ),
        textScale: 2,
      ),
    );

    expect(find.text('0'), findsNothing);
    expect(find.text('99'), findsOneWidget);
    expect(find.text('99+'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    final wrapperRect = tester.getRect(find.byKey(wrapperKey));
    final boundaryLabelRect = tester.getRect(find.text('99'));
    expect(wrapperRect.size, const Size(24, 24));
    expect(boundaryLabelRect.left, lessThan(wrapperRect.left));
    expect(boundaryLabelRect.right, lessThanOrEqualTo(wrapperRect.right));
    expect(tester.getSize(find.byKey(zeroLabelKey)), Size.zero);
  });

  testWidgets('status dot preserves the reviewed seven-pixel default', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const CatchStatusIndicator()));

    expect(
      tester.getSize(find.byType(CatchStatusIndicator)),
      const Size.square(CatchLayout.badgeMdDotExtent),
    );
  });
  testWidgets(
    'count and status markers speak caller copy without duplicate labels',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _wrap(
            const Column(
              children: [
                CatchCountBadge.label(
                  count: 120,
                  semanticsLabel: '120 unread messages',
                ),
                CatchCountBadge.label(
                  count: 0,
                  semanticsLabel: 'No unread messages',
                ),
                CatchStatusIndicator(
                  size: CatchSpacing.s2,
                  semanticsLabel: 'New connection',
                ),
              ],
            ),
          ),
        );
        expect(find.text('99+'), findsOneWidget);
        expect(find.text('0'), findsNothing);
        expect(find.bySemanticsLabel('120 unread messages'), findsOneWidget);
        expect(find.bySemanticsLabel('No unread messages'), findsOneWidget);
        expect(find.bySemanticsLabel('New connection'), findsOneWidget);
        expect(find.bySemanticsLabel('99+'), findsNothing);
        expect(
          tester.getSize(find.byType(CatchStatusIndicator)),
          const Size.square(CatchSpacing.s2),
        );
      } finally {
        semantics.dispose();
      }
    },
  );
}

Widget _wrap(Widget child, {double textScale = 1}) {
  return MaterialApp(
    theme: AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}
