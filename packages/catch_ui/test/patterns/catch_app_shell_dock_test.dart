import 'dart:async';

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

const _frame = Duration(milliseconds: 16);
const _homeIndicator = 34.0;
const _phone = Size(390, 844);

final _bar = find.byType(CatchTabBar<String>);
final _publish = find.widgetWithText(CatchButton, 'Publish');

final _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

CatchDock _dock([CatchDockPlacement placement = CatchDockPlacement.auto]) =>
    CatchDock(
      placement: placement,
      primary: CatchDockAction(label: 'Publish', onPressed: () {}),
    );

CatchScreen _root({CatchDock? dock}) => CatchScreen(
  topBar: const CatchTopBar(
    variant: CatchTopBarVariant.tabHome,
    title: 'Events',
  ),
  body: const Text('Events body'),
  dock: dock,
);

CatchScreen _inner({CatchDock? dock, String title = 'Plan'}) => CatchScreen(
  topBar: CatchTopBar(
    variant: CatchTopBarVariant.tool,
    title: title,
    back: const CatchTopBarBack(),
  ),
  body: Text('$title body'),
  dock: dock,
);

/// A message thread with its composer across the foot.
CatchScreen _thread() => CatchScreen.thread(
  topBar: const CatchTopBar(
    variant: CatchTopBarVariant.tool,
    title: 'Aanya',
    back: CatchTopBarBack(),
  ),
  body: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: CatchMessageList<int>(
          messages: const [0, 1],
          itemBuilder: (_, message, _, _) => Text('message $message'),
        ),
      ),
      CatchComposerInput(
        placeholder: 'Message',
        sendLabel: 'Send',
        onSend: (_) {},
      ),
    ],
  ),
);

/// A phone shell whose bar yields to a dock, holding a navigator on [root].
Future<NavigatorState> _pumpShell(
  WidgetTester tester, {
  required Widget root,
  Size size = _phone,
  bool yields = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = const FakeViewPadding(bottom: _homeIndicator);
  addTearDown(tester.view.reset);
  final platform = defaultTargetPlatform;
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(
        theme: CatchThemeMode.day,
        // CatchTheme is built once per test isolate, so the platform is set
        // on the subtree.
        child: Builder(
          builder: (context) => Theme(
            data: Theme.of(context).copyWith(platform: platform),
            child: CatchAppShell(
              navigationYieldsToDock: yields,
              navigation: CatchTabBar<String>(
                items: [
                  CatchTabBarItem<String>(
                    id: 'today',
                    icon: CatchIcons.home,
                    label: 'Today',
                  ),
                  CatchTabBarItem<String>(
                    id: 'events',
                    icon: CatchIcons.event,
                    label: 'Events',
                  ),
                ],
                active: 'events',
                onChanged: (_) {},
              ),
              child: Navigator(
                key: navigator,
                onGenerateRoute: (_) =>
                    MaterialPageRoute<void>(builder: (_) => root),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return navigator.currentState!;
}

void _push(NavigatorState navigator, Widget page) =>
    unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => page)));

/// Whether a dock is painted: the frame withholds one while the shell's bar
/// is still there.
bool _dockShown(WidgetTester tester) => tester
    .widgetList<Visibility>(
      find.ancestor(
        of: find.byKey(const ValueKey<String>('catch_screen.dock')),
        matching: find.byType(Visibility),
      ),
    )
    .any((slot) => slot.visible);

/// Pumps one frame at a time until nothing moves. No frame shows two bars,
/// and a dock is in the same place on every frame that shows it.
Future<void> _settleFrameByFrame(WidgetTester tester) async {
  final tops = <double>{};
  await tester.pump();
  for (var frame = 0; frame < 120; frame += 1) {
    final dock = _dockShown(tester);
    expect(
      dock && _bar.evaluate().isNotEmpty,
      isFalse,
      reason: 'frame $frame shows the dock and the tab bar',
    );
    if (dock) tops.add(tester.getTopLeft(_publish).dy);
    if (!tester.binding.hasScheduledFrame) break;
    await pumpUiFor(tester, _frame);
  }
  expect(tester.binding.hasScheduledFrame, isFalse);
  expect(tops.length, lessThanOrEqualTo(1), reason: 'the dock moved: $tops');
}

void _expectDockAtTheBottom(WidgetTester tester) {
  expect(_bar, findsNothing);
  expect(_dockShown(tester), isTrue);
  expect(tester.getRect(find.byType(CatchDock)).bottom, _phone.height);
  final gap = _phone.height - tester.getRect(_publish).bottom;
  expect(gap, greaterThanOrEqualTo(_homeIndicator));
  expect(gap, lessThan(_homeIndicator + CatchSpacing.s8));
}

void main() {
  testWidgets(
    'an inner page with a dock takes the place of the tab bar, and leaving '
    'it brings the bar back',
    (tester) async {
      final navigator = await _pumpShell(tester, root: _root());
      await _settleFrameByFrame(tester);
      expect(_bar, findsOneWidget);

      _push(navigator, _inner(dock: _dock()));
      await _settleFrameByFrame(tester);
      _expectDockAtTheBottom(tester);

      navigator.pop();
      await tester.pump();
      await tester.pump();
      expect(_bar, findsOneWidget, reason: 'back as the page starts to leave');
      await _settleFrameByFrame(tester);
      expect(_bar, findsOneWidget);
      expect(find.byType(CatchDock), findsNothing);
    },
    variant: _platforms,
  );

  testWidgets('a dock that arrives later never shows with the bar or moves', (
    tester,
  ) async {
    final ready = ValueNotifier(false);
    addTearDown(ready.dispose);
    final navigator = await _pumpShell(tester, root: _root());
    _push(
      navigator,
      ValueListenableBuilder(
        valueListenable: ready,
        builder: (_, value, _) => _inner(dock: value ? _dock() : null),
      ),
    );
    await _settleFrameByFrame(tester);
    expect(_bar, findsOneWidget);

    ready.value = true;
    await _settleFrameByFrame(tester);
    _expectDockAtTheBottom(tester);

    ready.value = false;
    await _settleFrameByFrame(tester);
    expect(_bar, findsOneWidget);
  }, variant: _platforms);

  testWidgets('the page under a dock page never moves', (tester) async {
    final navigator = await _pumpShell(
      tester,
      root: CatchScreen(
        topBar: const CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          title: 'Events',
        ),
        body: CatchStack(
          children: [
            for (var row = 0; row < 40; row += 1)
              SizedBox(height: 64, child: Text('Event $row')),
          ],
        ),
      ),
    );
    await _settleFrameByFrame(tester);
    final last = find.text('Event 39', skipOffstage: false);
    final scroll = Scrollable.of(tester.element(last)).position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await _settleFrameByFrame(tester);
    final offset = scroll.pixels;
    final height = tester.getTopLeft(last).dy;
    expect(
      tester.getRect(last).bottom,
      lessThanOrEqualTo(tester.getRect(_bar).top),
    );

    Future<void> settle(String when) async {
      await tester.pump();
      for (var frame = 0; frame < 60; frame += 1) {
        expect(scroll.pixels, offset, reason: '$when, frame $frame');
        await pumpUiFor(tester, _frame);
      }
      expect(tester.getTopLeft(last).dy, height, reason: when);
    }

    _push(navigator, _inner(dock: _dock()));
    await settle('opening');
    _expectDockAtTheBottom(tester);
    navigator.pop();
    await settle('closing');
    expect(_bar, findsOneWidget);
  }, variant: _platforms);

  testWidgets('a page over a dock page decides for itself', (tester) async {
    final navigator = await _pumpShell(tester, root: _root());
    _push(navigator, _inner(dock: _dock()));
    await _settleFrameByFrame(tester);

    _push(navigator, _inner(title: 'Guests'));
    await tester.pump();
    await tester.pump();
    expect(_bar, findsOneWidget, reason: 'back as the page is covered');
    await _settleFrameByFrame(tester);
    expect(_bar, findsOneWidget);

    navigator.pop();
    await _settleFrameByFrame(tester);
    _expectDockAtTheBottom(tester);
  }, variant: _platforms);

  testWidgets('from one dock page to the next the bar never comes back', (
    tester,
  ) async {
    final navigator = await _pumpShell(tester, root: _root());
    _push(navigator, _inner(dock: _dock()));
    await _settleFrameByFrame(tester);

    _push(
      navigator,
      CatchScreen(
        topBar: const CatchTopBar(
          variant: CatchTopBarVariant.step,
          title: 'Payouts',
          step: CatchTopBarStep(index: 3, total: 3, label: 'Step 3 of 3'),
        ),
        body: const Text('Payouts body'),
        dock: _dock(),
      ),
    );
    await tester.pump();
    for (var frame = 0; frame < 40; frame += 1) {
      expect(_bar, findsNothing, reason: 'frame $frame');
      await pumpUiFor(tester, _frame);
    }
    _expectDockAtTheBottom(tester);
  }, variant: _platforms);

  testWidgets("a tab's root keeps the bar above its dock", (tester) async {
    await _pumpShell(tester, root: _root(dock: _dock()));
    await pumpUi(tester);
    expect(_bar, findsOneWidget);
    expect(_dockShown(tester), isTrue);
    expect(
      tester.getRect(_publish).bottom,
      lessThanOrEqualTo(tester.getRect(_bar).top),
    );
  }, variant: _platforms);

  testWidgets('an inner page without a dock keeps the bar', (tester) async {
    final navigator = await _pumpShell(tester, root: _root());
    _push(navigator, _inner());
    await _settleFrameByFrame(tester);
    expect(_bar, findsOneWidget);
  });

  testWidgets('a pane dock keeps the bar', (tester) async {
    final navigator = await _pumpShell(tester, root: _root());
    _push(navigator, _inner(dock: _dock(CatchDockPlacement.pane)));
    await pumpUi(tester);
    expect(_bar, findsOneWidget);
    expect(_dockShown(tester), isTrue);
  });

  testWidgets('a sheet over a dock page leaves the bar away', (tester) async {
    final navigator = await _pumpShell(tester, root: _root());
    _push(navigator, _inner(dock: _dock()));
    await _settleFrameByFrame(tester);
    unawaited(
      showModalBottomSheet<void>(
        context: tester.element(find.text('Plan body')),
        builder: (_) => const Text('Sheet body'),
      ),
    );
    await _settleFrameByFrame(tester);
    expect(find.text('Sheet body'), findsOneWidget);
    _expectDockAtTheBottom(tester);
    navigator.pop();
    await _settleFrameByFrame(tester);
    _expectDockAtTheBottom(tester);
  });

  testWidgets('a dock inside a sheet leaves the bar where it is', (
    tester,
  ) async {
    await _pumpShell(tester, root: _root());
    await pumpUi(tester);
    unawaited(
      showModalBottomSheet<void>(
        context: tester.element(find.text('Events body')),
        builder: (_) => _inner(dock: _dock(), title: 'Sheet'),
      ),
    );
    await pumpUi(tester);
    expect(find.text('Sheet body'), findsOneWidget);
    expect(_bar, findsOneWidget);
  });

  testWidgets('the keyboard over a dock page changes nothing when it goes', (
    tester,
  ) async {
    final navigator = await _pumpShell(tester, root: _root());
    _push(navigator, _inner(dock: _dock()));
    await _settleFrameByFrame(tester);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await _settleFrameByFrame(tester);
    expect(_bar, findsNothing);
    expect(tester.getRect(find.byType(CatchDock)).bottom, _phone.height - 300);

    tester.view.viewInsets = FakeViewPadding.zero;
    await _settleFrameByFrame(tester);
    _expectDockAtTheBottom(tester);
  });

  testWidgets('a rail stays beside a dock page', (tester) async {
    final navigator = await _pumpShell(
      tester,
      root: _root(),
      size: const Size(700, 900),
    );
    _push(navigator, _inner(dock: _dock(CatchDockPlacement.bar)));
    await pumpUi(tester);
    expect(tester.getSize(_bar).width, GeneratedCatchLayoutTokens.rail);
    expect(_dockShown(tester), isTrue);
  });

  testWidgets('a shell that does not yield keeps its bar', (tester) async {
    final navigator = await _pumpShell(tester, root: _root(), yields: false);
    _push(navigator, _inner(dock: _dock()));
    await pumpUi(tester);
    expect(_bar, findsOneWidget);
    expect(_dockShown(tester), isTrue);
  });

  testWidgets('a page over the whole shell changes nothing inside it', (
    tester,
  ) async {
    final navigator = await _pumpShell(tester, root: _root());
    _push(navigator, _inner(dock: _dock()));
    await _settleFrameByFrame(tester);

    final outer = Navigator.of(navigator.context, rootNavigator: true);
    unawaited(
      outer.push(
        MaterialPageRoute<void>(builder: (_) => const Text('Whole window')),
      ),
    );
    await pumpUi(tester);
    outer.pop();
    await tester.pump();
    for (var frame = 0; frame < 40; frame += 1) {
      expect(_bar, findsNothing, reason: 'frame $frame');
      expect(_dockShown(tester), isTrue, reason: 'frame $frame');
      await pumpUiFor(tester, _frame);
    }
    _expectDockAtTheBottom(tester);
  });

  testWidgets(
    'a thread takes the place of the tab bar, so its composer is in reach',
    (tester) async {
      final navigator = await _pumpShell(tester, root: _root());
      _push(navigator, _thread());
      await _settleFrameByFrame(tester);

      expect(_bar, findsNothing);
      final composer = tester.getRect(find.byType(CatchComposerInput));
      expect(composer.bottom, _phone.height);
      final field = tester.getRect(find.byType(CatchTextInput));
      expect(
        _phone.height - field.bottom,
        inInclusiveRange(
          _homeIndicator + CatchSpacing.s2,
          _homeIndicator + CatchSpacing.s3,
        ),
      );
      await tester.enterText(find.byType(CatchTextInput), 'Doors at eight');
      await tester.pump();
      expect(
        find.byKey(CatchComposerInput.sendButtonKey).hitTestable(),
        findsOneWidget,
      );

      navigator.pop();
      await _settleFrameByFrame(tester);
      expect(_bar, findsOneWidget);
    },
    variant: _platforms,
  );

  testWidgets('a phone conversation in any other frame says so', (
    tester,
  ) async {
    CatchScreen fixed() => CatchScreen.fixed(
      body: CatchMessageList<int>(
        messages: const [0],
        itemBuilder: (_, message, _, _) => Text('message $message'),
      ),
    );
    await _pumpShell(tester, root: fixed());
    expect(tester.takeException(), isAssertionError);

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpShell(tester, root: fixed(), size: const Size(700, 900));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a rail stays beside a thread', (tester) async {
    final navigator = await _pumpShell(
      tester,
      root: _root(),
      size: const Size(700, 900),
    );
    _push(navigator, _thread());
    await pumpUi(tester);
    expect(tester.getSize(_bar).width, GeneratedCatchLayoutTokens.rail);
  });
}
