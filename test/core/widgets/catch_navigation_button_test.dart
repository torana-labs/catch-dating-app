import 'dart:ui' show SemanticsAction, Tristate;

import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'preview glyph and committed route semantics remain independent',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        for (final (status, visual, committed) in [
          (CatchNavigationButtonStatus.unselected, false, false),
          (CatchNavigationButtonStatus.selected, true, true),
          (CatchNavigationButtonStatus.preview, true, false),
          (CatchNavigationButtonStatus.retainedSelection, false, true),
        ]) {
          await tester.pumpWidget(
            _wrap(
              CatchNavigationButton<String>.sharedIndicator(
                item: _item,
                status: status,
                showSelectedLabel: false,
                onTap: () {},
              ),
            ),
          );
          await tester.pump(CatchMotion.standard);
          final node = tester.getSemantics(
            find.byType(CatchNavigationButton<String>),
          );
          expect(node.flagsCollection.isSelected == Tristate.isTrue, committed);
          expect(
            node.getSemanticsData().hasAction(SemanticsAction.tap),
            isTrue,
          );
          expect(node.label, 'Inbox');
          expect(
            find.byIcon(visual ? CatchIcons.conversations : CatchIcons.chat),
            findsOneWidget,
          );
          // The bottom bar labels every destination.
          expect(find.text('Inbox'), findsOneWidget);
        }
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets('a destination exposes its value, hint, tap and long press', (
    tester,
  ) async {
    var taps = 0;
    var longPresses = 0;
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        _wrap(
          CatchNavigationButton<String>.sharedIndicator(
            item: CatchTabBarItem(
              id: 'inbox',
              icon: CatchIcons.chat,
              activeIcon: CatchIcons.conversations,
              label: 'Inbox',
              badgeCount: 104,
              semanticValue: '104 unread messages',
              semanticHint: 'Hold for options',
              onLongPress: () => longPresses++,
            ),
            status: CatchNavigationButtonStatus.selected,
            showSelectedLabel: true,
            onTap: () => taps++,
          ),
        ),
      );
      final button = find.byType(CatchNavigationButton<String>);
      final node = find.semantics.byLabel('Inbox').evaluate().single;
      expect(node.value, '104 unread messages');
      expect(node.hint, 'Hold for options');
      expect(node.flagsCollection.isSelected == Tristate.isTrue, isTrue);
      node.owner!.performAction(node.id, SemanticsAction.tap);
      expect(taps, 1);
      node.owner!.performAction(node.id, SemanticsAction.longPress);
      expect(longPresses, 1);
      await tester.tap(button);
      expect(taps, 2);
      await tester.longPress(button);
      expect(longPresses, 2);
      expect(taps, 2);
      expect(find.text('99+'), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('the bar that owns the indicator also owns the haptic', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        CatchNavigationButton.sharedIndicator(
          item: _item,
          status: CatchNavigationButtonStatus.unselected,
          showSelectedLabel: false,
          onTap: () => taps++,
        ),
      ),
    );
    calls.clear();
    await tester.tap(find.byType(CatchNavigationButton<String>));
    expect(taps, 1);
    expect(calls.where((c) => c.method == 'HapticFeedback.vibrate'), isEmpty);
  });

  testWidgets(
    'a disabled destination omits activation and keeps its selected glyph',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _wrap(
            CatchNavigationButton<String>.sharedIndicator(
              item: CatchTabBarItem(
                id: 'account',
                icon: CatchIcons.person,
                label: 'Account',
                iconWidget: const SizedBox(key: ValueKey('inactive glyph')),
                activeIconWidget: const SizedBox(key: ValueKey('active glyph')),
              ),
              status: CatchNavigationButtonStatus.selected,
              showSelectedLabel: true,
            ),
          ),
        );
        final node = tester.getSemantics(
          find.byType(CatchNavigationButton<String>),
        );
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
        expect(node.label, 'Account');
        expect(find.byKey(const ValueKey('active glyph')), findsOneWidget);
        expect(find.byKey(const ValueKey('inactive glyph')), findsNothing);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'navigation count preserves glyph box at zero and 99+ with custom content',
    (tester) async {
      for (final count in [0, 7, 104]) {
        await tester.pumpWidget(
          _wrap(
            CatchCountBadge.navigationIcon(
              key: const ValueKey('navigation-icon'),
              icon: CatchIcons.chat,
              color: Colors.black,
              count: count,
              child: const SizedBox(
                key: ValueKey('glyph'),
                width: 20,
                height: 20,
              ),
            ),
          ),
        );
        expect(
          tester.getSize(find.byKey(const ValueKey('navigation-icon'))),
          const Size.square(CatchLayout.tabBarIconBoxExtent),
        );
        expect(
          tester.getCenter(find.byKey(const ValueKey('glyph'))),
          tester.getCenter(find.byKey(const ValueKey('navigation-icon'))),
        );
        expect(
          find.text(catchCountLabel(count)),
          count == 0 ? findsNothing : findsOneWidget,
        );
        expect(find.byType(Icon), findsNothing);
      }
    },
  );
}

final _item = CatchTabBarItem<String>(
  id: 'inbox',
  icon: CatchIcons.chat,
  activeIcon: CatchIcons.conversations,
  label: 'Inbox',
);

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240),
        child: child,
      ),
    ),
  ),
);
