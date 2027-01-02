import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: CatchRoot(
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 390, child: child),
          ),
        ),
      ),
    ),
  );

  testWidgets('its label stands where a text field has its own', (
    tester,
  ) async {
    await pump(
      tester,
      CatchSection(
        children: [
          CatchTextField(label: 'Venue', value: '', onChanged: (_) {}),
          const CatchControlField(
            label: 'Day',
            child: SizedBox(key: ValueKey('days'), height: 50),
          ),
          CatchTextField(label: 'Starts', value: '', onChanged: (_) {}),
        ],
      ),
    );
    final labels = [
      for (final label in ['Venue', 'Day', 'Starts'])
        tester.getTopLeft(find.text(label)),
    ];
    expect({for (final label in labels) label.dx}, {labels.first.dx});
    expect(
      tester.widget<Text>(find.text('Day')).style,
      tester.widget<Text>(find.text('Venue')).style,
    );
    // A section boxes its rows. These draw their own shapes, so none here.
    expect(
      find.descendant(
        of: find.byType(CatchSection),
        matching: find.byType(CatchSurface),
      ),
      findsNothing,
    );

    final box = find.byKey(const ValueKey('catch-field-input-box')).first;
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('days'))).dy - labels[1].dy,
      tester.getTopLeft(box).dy - labels[0].dy,
    );
  });

  testWidgets('a screen reader hears the label, then the control', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(
      tester,
      const CatchControlField(
        label: 'Day',
        optional: true,
        child: Text('Saturday'),
      ),
    );
    expect(find.bySemanticsLabel('Day, optional'), findsOneWidget);
    expect(find.bySemanticsLabel('Saturday'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('an error takes the place of the help', (tester) async {
    CatchControlField field(String? error) => CatchControlField(
      label: 'Day',
      help: 'The day guests arrive',
      error: error,
      child: const SizedBox(height: 50),
    );
    await pump(tester, field(null));
    expect(find.text('The day guests arrive'), findsOneWidget);
    await pump(tester, field('Pick a day'));
    expect(find.text('Pick a day'), findsOneWidget);
    expect(find.text('The day guests arrive'), findsNothing);
  });
}
