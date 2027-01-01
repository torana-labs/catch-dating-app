import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

/// Counts its own builds and taps, so a test can tell a kept view from a
/// rebuilt one.
class _Counter extends StatefulWidget {
  const _Counter(this.name, {this.tall = true});

  final String name;
  final bool tall;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextButton(
        key: ValueKey('${widget.name}-tap'),
        onPressed: () => setState(() => taps++),
        child: Text('${widget.name} $taps'),
      ),
      if (widget.tall) const SizedBox(height: 3000),
    ],
  );
}

/// Counts the frames its ticker runs.
class _Ticking extends StatefulWidget {
  const _Ticking();

  @override
  State<_Ticking> createState() => _TickingState();
}

class _TickingState extends State<_Ticking>
    with SingleTickerProviderStateMixin {
  int ticks = 0;
  late final Ticker _ticker = createTicker((_) => ticks++)..start();

  @override
  void initState() {
    super.initState();
    _ticker;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(height: 100);
}

/// A host that owns the selection, as a route would, and notes every view
/// it was asked for.
class _Views extends StatefulWidget {
  const _Views({this.onSelected, this.people = const _Counter('people')});

  final ValueChanged<String>? onSelected;
  final Widget people;

  @override
  State<_Views> createState() => _ViewsState();
}

class _ViewsState extends State<_Views> {
  String selected = 'people';
  final List<String> asked = <String>[];

  void select(String view) => setState(() => selected = view);

  void _ask(String view) {
    asked.add(view);
    select(view);
  }

  @override
  Widget build(BuildContext context) => CatchViewScreen<String>(
    topBar: const CatchTopBar(
      variant: CatchTopBarVariant.tabHome,
      title: 'People',
    ),
    label: 'People views',
    selected: selected,
    onSelected: widget.onSelected ?? _ask,
    views: [
      CatchScreenView(
        value: 'people',
        label: 'People',
        actions: const [
          CatchButton(key: ValueKey('add'), label: 'Add', onPressed: null),
        ],
        body: widget.people,
      ),
      CatchScreenView(
        value: 'messages',
        label: 'Messages',
        count: 3,
        actions: const [
          CatchButton(
            key: ValueKey('message'),
            label: 'Message',
            onPressed: null,
          ),
        ],
        dock: const CatchDock(
          key: ValueKey('dock'),
          primary: CatchDockAction(label: 'Message everyone'),
        ),
        body: const _Counter('messages'),
      ),
      const CatchScreenView(
        value: 'forms',
        label: 'Forms',
        // A header as tall as People's, so no relayout reports the scroll.
        actions: [
          CatchButton(
            key: ValueKey('new-form'),
            label: 'Form',
            onPressed: null,
          ),
        ],
        body: _Counter('forms', tall: false),
      ),
    ],
  );
}

const _phone = Size(400, 800);
const _tablet = Size(1000, 800);

Future<_ViewsState> _pump(
  WidgetTester tester, {
  ValueChanged<String>? onSelected,
  Widget people = const _Counter('people'),
  Size size = _phone,
  TextDirection direction = TextDirection.ltr,
  bool reduceMotion = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          // The test font's letters are about twice as wide as the app's. At
          // half size the switcher's words fit side by side, as on a phone.
          textScaler: const TextScaler.linear(.5),
        ),
        child: Directionality(textDirection: direction, child: child!),
      ),
      home: CatchRoot(
        theme: CatchThemeMode.day,
        child: _Views(onSelected: onSelected, people: people),
      ),
    ),
  );
  await tester.pump();
  return tester.state<_ViewsState>(find.byType(_Views));
}

Finder _option(String label) => find.descendant(
  of: find.byKey(const ValueKey('catch_view_screen.switcher')),
  matching: find.text(label),
);

/// Lands a finger at [from] and moves it by [dx] past the touch slop, so the
/// body has moved by exactly [dx]. The finger stays down and still.
Future<TestGesture> _drag(WidgetTester tester, Offset from, double dx) async {
  final finger = await tester.startGesture(from);
  await finger.moveBy(Offset(20 * dx.sign, 0));
  await finger.moveBy(Offset(dx, 0));
  await tester.pump();
  return finger;
}

const _middle = Offset(200, 500);

Rect _pill(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('catch_segmented.pill')));

/// Where a view's first line is, from the left.
double _left(WidgetTester tester, String view) =>
    tester.getCenter(find.byKey(ValueKey('$view-tap'))).dx;

Color? _ink(WidgetTester tester, String label) =>
    DefaultTextStyle.of(tester.element(_option(label))).style.color;

bool _scrolled(WidgetTester tester) =>
    CatchScreenScope.scrolledOf(tester.element(find.byType(CatchTopBar)));

void main() {
  testWidgets('one header with the shown view actions, and a switcher that '
      'asks the owner rather than switching itself', (tester) async {
    final asked = <String>[];
    await _pump(tester, onSelected: asked.add);

    expect(find.byType(CatchScreen), findsOneWidget);
    expect(find.byType(CatchTopBar), findsOneWidget);
    expect(find.byKey(const ValueKey('add')), findsOneWidget);
    expect(find.byKey(const ValueKey('message')), findsNothing);
    for (final label in ['People', 'Messages', 'Forms']) {
      expect(_option(label), findsOneWidget);
    }
    // The switcher rides in the header, so the scroll hairline is under it.
    expect(
      find.descendant(
        of: find.byType(CatchTopBar),
        matching: find.byKey(const ValueKey('catch_view_screen.switcher')),
      ),
      findsOneWidget,
    );

    await tester.tap(_option('Messages'));
    await tester.tap(_option('People'));
    await tester.pump();
    // The owner decides: the switch shows nothing until selected changes,
    // and the selected view is never asked for again.
    expect(asked, ['messages']);
    expect(find.text('people 0'), findsOneWidget);
  });

  testWidgets('views build when first shown and keep their state after', (
    tester,
  ) async {
    final views = await _pump(tester);
    expect(find.text('messages 0', skipOffstage: false), findsNothing);

    await tester.tap(find.byKey(const ValueKey('people-tap')));
    await tester.pump();
    views.select('messages');
    await pumpUi(tester);

    // Same screen element: the frame never left the tree.
    expect(find.byType(CatchScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('message')), findsOneWidget);
    expect(find.byKey(const ValueKey('add')), findsNothing);
    expect(find.byKey(const ValueKey('dock')), findsOneWidget);
    expect(find.text('messages 0'), findsOneWidget);

    views.select('people');
    await pumpUi(tester);
    expect(find.text('people 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('dock')), findsNothing);
    // Messages stays built offstage, with its tickers off.
    final hidden = find.ancestor(
      of: find.text('messages 0', skipOffstage: false),
      matching: find.byType(TickerMode, skipOffstage: false),
    );
    expect(tester.widget<TickerMode>(hidden.first).enabled, isFalse);
  });

  testWidgets('each view keeps its own scroll, and the header hairline '
      'follows the view on screen', (tester) async {
    final views = await _pump(tester);
    // Build every view first: a view shown for the first time reports its
    // own scroll anyway, so only an already-built one proves the frame
    // re-announces the view it shows.
    for (final view in ['messages', 'forms', 'people']) {
      views.select(view);
      await pumpUi(tester);
    }

    await tester.drag(find.text('people 0'), const Offset(0, -300));
    await pumpUi(tester);
    expect(_scrolled(tester), isTrue);

    views.select('forms');
    await pumpUi(tester);
    expect(_scrolled(tester), isFalse);

    views.select('people');
    await pumpUi(tester);
    expect(_scrolled(tester), isTrue);
    expect(
      tester.getTopLeft(find.text('people 0')).dy,
      lessThan(tester.getTopLeft(find.byType(CatchPageTabBar<String>)).dy),
    );
  });

  group('on a phone', () {
    testWidgets('a drag past halfway settles on the neighbor and asks for it '
        'once', (tester) async {
      final views = await _pump(tester);

      final finger = await _drag(tester, _middle, -240);
      expect(views.asked, isEmpty);
      // The header belongs to the selected view until the body settles.
      expect(find.byKey(const ValueKey('add')), findsOneWidget);
      await finger.up();
      await pumpUi(tester);

      expect(views.asked, ['messages']);
      expect(_left(tester, 'messages'), 200);
      expect(find.text('people 0'), findsNothing);
      expect(find.byKey(const ValueKey('message')), findsOneWidget);
    });

    testWidgets('between two items each label takes its ink from the pill '
        'over it, and at rest the labels draw plainly', (tester) async {
      await _pump(tester);
      final masked = find.descendant(
        of: find.byKey(const ValueKey('catch_view_screen.switcher')),
        matching: find.byType(ShaderMask),
      );
      expect(masked, findsNothing);

      final finger = await _drag(tester, _middle, -160);
      expect(masked, findsOneWidget);
      // Both labels sit inside the one mask, so the pill inks whichever
      // part of either it covers.
      expect(
        find.descendant(of: masked, matching: find.text('People')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: masked, matching: find.text('Messages')),
        findsOneWidget,
      );
      await finger.up();
      await pumpUi(tester);

      expect(masked, findsNothing);
    });

    testWidgets('a short drag settles back and asks for nothing', (
      tester,
    ) async {
      final views = await _pump(tester);

      final finger = await _drag(tester, _middle, -120);
      expect(_left(tester, 'people'), 80);
      await finger.up();
      await pumpUi(tester);

      expect(views.asked, isEmpty);
      expect(_left(tester, 'people'), 200);
    });

    testWidgets('a fling goes to the neighbor, and nothing is past the ends', (
      tester,
    ) async {
      final views = await _pump(tester);

      await tester.flingFrom(_middle, const Offset(-100, 0), 1000);
      await pumpUi(tester);
      expect(views.asked, ['messages']);

      await tester.flingFrom(_middle, const Offset(100, 0), 1000);
      await pumpUi(tester);
      await tester.flingFrom(_middle, const Offset(100, 0), 1000);
      await pumpUi(tester);
      expect(views.asked, ['messages', 'people']);
      expect(_left(tester, 'people'), 200);
    });

    testWidgets('a finger that catches the body between two views asks for '
        'the one it settles on', (tester) async {
      final views = await _pump(tester);

      final first = await _drag(tester, _middle, -240);
      await first.up();
      await tester.pump();
      await pumpUiFor(tester, const Duration(milliseconds: 32));
      final caught = await tester.startGesture(_middle);
      await tester.pump();
      expect(views.asked, isEmpty);
      await caught.up();
      await pumpUi(tester);

      expect(views.asked, ['messages']);
      expect(_left(tester, 'messages'), 200);
    });

    testWidgets('the pill follows the finger, and the ink changes halfway', (
      tester,
    ) async {
      await _pump(tester);
      final first = _pill(tester);
      final selected = _ink(tester, 'People');
      final plain = _ink(tester, 'Messages');
      expect(selected, isNot(plain));

      final finger = await _drag(tester, _middle, -160);
      final partway = _pill(tester);
      expect(_ink(tester, 'People'), selected);
      await finger.moveBy(const Offset(-80, 0));
      await tester.pump();
      expect(_ink(tester, 'People'), plain);
      expect(_ink(tester, 'Messages'), selected);
      await finger.up();
      await pumpUi(tester);

      final second = _pill(tester);
      expect(
        partway.left,
        moreOrLessEquals(first.left + (second.left - first.left) * 0.4),
      );
      expect(
        partway.width,
        moreOrLessEquals(first.width + (second.width - first.width) * 0.4),
      );
    });

    testWidgets('a view selected from outside slides in and is not asked for', (
      tester,
    ) async {
      final views = await _pump(tester);

      views.select('messages');
      await tester.pump();
      await tester.pump();
      await pumpUiFor(tester, const Duration(milliseconds: 32));
      expect(_left(tester, 'messages'), inExclusiveRange(200, 600));
      expect(find.text('people 0'), findsOneWidget);
      await pumpUi(tester);

      expect(_left(tester, 'messages'), 200);
      expect(views.asked, isEmpty);
    });

    testWidgets('a switch past a neighbor never builds the view between', (
      tester,
    ) async {
      final views = await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('people-tap')));
      await tester.pump();

      Future<void> slideTo(String view) async {
        views.select(view);
        await tester.pump();
        while (tester.binding.hasScheduledFrame) {
          await pumpUiFor(tester, const Duration(milliseconds: 16));
          expect(find.text('messages 0', skipOffstage: false), findsNothing);
        }
        expect(_left(tester, view), 200);
      }

      final first = _pill(tester);
      await slideTo('forms');
      expect(_pill(tester).left, greaterThan(first.left));
      await slideTo('people');

      // The views kept their state while they changed places.
      expect(find.text('people 1'), findsOneWidget);
      expect(_pill(tester), first);
      expect(views.asked, isEmpty);

      // The order is back, so the neighbor is still the view between.
      final finger = await _drag(tester, _middle, -240);
      await finger.up();
      await pumpUi(tester);
      expect(views.asked, ['messages']);
    });

    testWidgets('a view selected during a slide wins', (tester) async {
      final views = await _pump(tester);

      views.select('forms');
      await tester.pump();
      await tester.pump();
      await pumpUiFor(tester, const Duration(milliseconds: 32));
      views.select('messages');
      await pumpUi(tester);

      expect(_left(tester, 'messages'), 200);
      expect(find.text('forms 0'), findsNothing);
      expect(views.asked, isEmpty);
    });

    testWidgets('with reduced motion a switch is instant and a drag still '
        'follows the finger', (tester) async {
      final views = await _pump(tester, reduceMotion: true);

      views.select('messages');
      await tester.pump();
      expect(_left(tester, 'messages'), 200);
      expect(find.text('people 0'), findsNothing);

      final finger = await _drag(tester, _middle, 100);
      expect(_left(tester, 'messages'), 300);
      expect(_left(tester, 'people'), -100);
      await finger.up();
      await pumpUi(tester);
      expect(views.asked, isEmpty);
    });

    testWidgets('a swipe away and back keeps each view scroll, and the header '
        'hairline follows', (tester) async {
      await _pump(tester);
      await tester.drag(find.text('people 0'), const Offset(0, -300));
      await pumpUi(tester);
      ScrollController primary(String view) => PrimaryScrollController.of(
        tester.element(
          find.ancestor(
            of: find.byKey(ValueKey('$view-tap')),
            matching: find.byType(CustomScrollView),
          ),
        ),
      );
      final people = primary('people');
      final offset = people.offset;
      expect(offset, greaterThan(0));
      expect(_scrolled(tester), isTrue);

      final away = await _drag(tester, _middle, -240);
      // Mid-drag the header still belongs to People.
      expect(_scrolled(tester), isTrue);
      await away.up();
      await pumpUi(tester);
      expect(primary('messages'), isNot(people));
      expect(primary('messages').offset, 0);
      expect(_scrolled(tester), isFalse);

      final back = await _drag(tester, _middle, 240);
      expect(_scrolled(tester), isFalse);
      await back.up();
      await pumpUi(tester);
      expect(people.offset, offset);
      expect(_scrolled(tester), isTrue);
    });

    testWidgets('a view that owns its scrolling reports it to the header', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = _phone;
      addTearDown(tester.view.reset);
      var selected = 'list';
      Widget rows(String name) => ListView(
        key: ValueKey(name),
        primary: false,
        children: const [SizedBox(height: 3000)],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: CatchRoot(
            theme: CatchThemeMode.day,
            child: StatefulBuilder(
              builder: (context, setState) => CatchViewScreen<String>(
                topBar: const CatchTopBar(
                  variant: CatchTopBarVariant.tabHome,
                  title: 'Chats',
                ),
                label: 'Chat views',
                selected: selected,
                onSelected: (view) => setState(() => selected = view),
                views: [
                  CatchScreenView.fixed(
                    value: 'list',
                    label: 'List',
                    body: rows('list'),
                  ),
                  CatchScreenView.fixed(
                    value: 'board',
                    label: 'Board',
                    body: rows('board'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await pumpUi(tester);
      await tester.drag(
        find.byKey(const ValueKey('list')),
        const Offset(0, -300),
      );
      await pumpUi(tester);
      expect(_scrolled(tester), isTrue);

      final away = await _drag(tester, _middle, -240);
      await away.up();
      await pumpUi(tester);
      expect(selected, 'board');
      expect(_scrolled(tester), isFalse);

      final back = await _drag(tester, _middle, 240);
      await back.up();
      await pumpUi(tester);
      expect(selected, 'list');
      expect(_scrolled(tester), isTrue);
    });

    testWidgets('a sideways list inside a view keeps its own drag', (
      tester,
    ) async {
      final rail = ScrollController();
      addTearDown(rail.dispose);
      final views = await _pump(
        tester,
        people: SizedBox(
          height: 600,
          child: ListView(
            controller: rail,
            scrollDirection: Axis.horizontal,
            children: const [SizedBox(width: 2000)],
          ),
        ),
      );

      final pill = _pill(tester);
      final finger = await _drag(tester, _middle, -240);
      expect(rail.offset, 240);
      expect(_pill(tester), pill);
      await finger.up();
      await pumpUi(tester);
      expect(views.asked, isEmpty);
      expect(views.selected, 'people');
    });

    testWidgets('right to left, the next view comes in from the left', (
      tester,
    ) async {
      final views = await _pump(tester, direction: TextDirection.rtl);
      final first = _pill(tester);

      final finger = await _drag(tester, _middle, 240);
      expect(_left(tester, 'messages'), 40);
      expect(_pill(tester).left, lessThan(first.left));
      await finger.up();
      await pumpUi(tester);

      expect(views.asked, ['messages']);
      expect(
        _pill(tester).center.dx,
        moreOrLessEquals(
          tester.getCenter(_option('Messages')).dx,
          epsilon: _pill(tester).width / 4,
        ),
      );
    });

    testWidgets('only a view on screen ticks, and focus skips the others', (
      tester,
    ) async {
      final views = await _pump(tester, people: const _Ticking());
      final people = tester.state<_TickingState>(find.byType(_Ticking));
      Future<bool> ticks() async {
        final before = people.ticks;
        await pumpUiFor(tester, const Duration(milliseconds: 16));
        await pumpUiFor(tester, const Duration(milliseconds: 16));
        return people.ticks > before;
      }

      bool focusable() => Focus.of(people.context).descendantsAreFocusable;

      expect(await ticks(), isTrue);
      expect(focusable(), isTrue);
      final finger = await _drag(tester, _middle, -240);
      expect(await ticks(), isTrue);
      await finger.up();
      await pumpUi(tester);

      expect(views.selected, 'messages');
      expect(await ticks(), isFalse);
      expect(focusable(), isFalse);
    });
  });

  testWidgets('a wide window\'s switcher is as wide as its views need', (
    tester,
  ) async {
    await _pump(tester, size: _tablet);
    final switcher = tester.getRect(
      find.byKey(const ValueKey<String>('catch_view_screen.switcher')),
    );
    final title = tester.getRect(find.text('People').first);
    expect(switcher.width, 3 * CatchLayout.viewTabMaxWidth);
    expect(switcher.left, title.left);
  });

  testWidgets('on a wide window a drag does nothing and a switch is instant', (
    tester,
  ) async {
    final views = await _pump(tester, size: _tablet);

    final finger = await _drag(tester, _middle, -240);
    expect(_left(tester, 'people'), 500);
    await finger.up();
    await pumpUi(tester);
    expect(views.asked, isEmpty);

    views.select('messages');
    await tester.pump();
    expect(_left(tester, 'messages'), 500);
    expect(find.text('people 0'), findsNothing);
    await pumpUi(tester);
    expect(views.asked, isEmpty);
  });

  testWidgets('a window that grows mid-drag lets the body settle', (
    tester,
  ) async {
    final views = await _pump(tester);
    final finger = await _drag(tester, _middle, -240);

    tester.view.physicalSize = _tablet;
    await pumpUi(tester);
    await finger.up();
    await pumpUi(tester);

    expect(views.asked, ['messages']);
    expect(_left(tester, 'messages'), 500);
  });

  group('on a page that can be swiped back', () {
    Future<_ViewsState> push(
      WidgetTester tester,
      TextDirection direction,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = _phone;
      addTearDown(tester.view.reset);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          builder: (context, child) =>
              Directionality(textDirection: direction, child: child!),
          home: const Text('Home'),
        ),
      );
      navigator.currentState!.push<void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              const CatchRoot(theme: CatchThemeMode.day, child: _Views()),
        ),
      );
      await pumpUi(tester);
      return tester.state<_ViewsState>(find.byType(_Views));
    }

    for (final direction in TextDirection.values) {
      final inward = direction == TextDirection.ltr ? 1.0 : -1.0;
      final edge = Offset(direction == TextDirection.ltr ? 10 : 390, 500);

      for (final view in ['people', 'messages']) {
        testWidgets(
          '${direction.name}: a drag from the edge goes back from $view',
          (tester) async {
            final views = await push(tester, direction);
            views.select(view);
            await pumpUi(tester);
            final pill = _pill(tester);

            final finger = await _drag(tester, edge, 240 * inward);
            // The whole page moves with the finger, and the body with it.
            expect(
              _pill(tester).left,
              moreOrLessEquals(pill.left + 240 * inward),
            );
            expect(_left(tester, view), moreOrLessEquals(200 + 240 * inward));
            await finger.up();
            await pumpUi(tester);

            expect(views.asked, isEmpty);
            expect(find.byType(_Views), findsNothing);
            expect(find.text('Home'), findsOneWidget);
          },
          variant: TargetPlatformVariant.only(TargetPlatform.iOS),
        );
      }

      testWidgets(
        '${direction.name}: the same drag from the middle switches views',
        (tester) async {
          final views = await push(tester, direction);
          views.select('messages');
          await pumpUi(tester);

          final finger = await _drag(tester, _middle, 240 * inward);
          await finger.up();
          await pumpUi(tester);

          expect(views.asked, ['people']);
          expect(find.byType(_Views), findsOneWidget);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    }
  });
}
