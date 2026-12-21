import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_helpers.dart';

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

/// A host that owns the selection, as a route would.
class _Views extends StatefulWidget {
  const _Views({this.onSelected});

  final ValueChanged<String>? onSelected;

  @override
  State<_Views> createState() => _ViewsState();
}

class _ViewsState extends State<_Views> {
  String selected = 'people';

  void select(String view) => setState(() => selected = view);

  @override
  Widget build(BuildContext context) => CatchViewScreen<String>(
    topBar: const CatchTopBar(
      variant: CatchTopBarVariant.tabHome,
      title: 'People',
    ),
    label: 'People views',
    selected: selected,
    onSelected: widget.onSelected ?? select,
    views: [
      CatchScreenView(
        value: 'people',
        label: 'People',
        actions: const [
          CatchButton(key: ValueKey('add'), label: 'Add', onPressed: null),
        ],
        body: const _Counter('people'),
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

Future<_ViewsState> _pump(
  WidgetTester tester, {
  ValueChanged<String>? onSelected,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(
        theme: CatchThemeMode.day,
        child: _Views(onSelected: onSelected),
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
    await tester.pump();

    // Same screen element: the frame never left the tree.
    expect(find.byType(CatchScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('message')), findsOneWidget);
    expect(find.byKey(const ValueKey('add')), findsNothing);
    expect(find.byKey(const ValueKey('dock')), findsOneWidget);
    expect(find.text('messages 0'), findsOneWidget);

    views.select('people');
    await tester.pump();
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
      await tester.pump();
    }

    await tester.drag(find.text('people 0'), const Offset(0, -300));
    await pumpUi(tester);
    expect(_scrolled(tester), isTrue);

    views.select('forms');
    await tester.pump();
    await tester.pump();
    expect(_scrolled(tester), isFalse);

    views.select('people');
    await tester.pump();
    await tester.pump();
    expect(_scrolled(tester), isTrue);
    expect(
      tester.getTopLeft(find.text('people 0')).dy,
      lessThan(tester.getTopLeft(find.byType(CatchPageTabBar<String>)).dy),
    );
  });
}
