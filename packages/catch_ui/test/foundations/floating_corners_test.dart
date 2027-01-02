import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

const _corner = Radius.circular(CatchRadius.xl);
const _allRound = BorderRadius.all(_corner);

/// Square where the sheet meets the bottom of the screen.
const _docked = BorderRadius.vertical(top: _corner);

Future<void> _open(
  WidgetTester tester,
  void Function(BuildContext context) show,
) async {
  await tester.pumpWidget(
    MaterialApp(
      // A fresh app each time, with nothing open from the one before.
      key: UniqueKey(),
      theme: CatchTheme.light,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => show(context),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await pumpUi(tester);
}

/// The corners of every Material the SDK drew inside [piece].
Set<BorderRadiusGeometry> _sdkCorners(WidgetTester tester, Type piece) => {
  for (final material in tester.widgetList<Material>(
    find.descendant(of: find.byType(piece), matching: find.byType(Material)),
  ))
    if (material.shape case final RoundedRectangleBorder shape)
      if (material.elevation > 0 || piece == BottomSheet) shape.borderRadius,
};

void main() {
  testWidgets('a dialog and a menu have the corners of a floating block', (
    tester,
  ) async {
    CatchPaintSurface surfaceIn(Type piece) => tester.widget(
      find.descendant(
        of: find.byType(piece),
        matching: find.byType(CatchPaintSurface),
      ),
    );

    await _open(
      tester,
      (context) => showDialog<void>(
        context: context,
        builder: (_) => const CatchDialog<void>(
          title: 'Leave this page?',
          message: 'Your changes are not saved.',
          actions: [CatchDialogAction(label: 'Leave', value: null)],
        ),
      ),
    );
    expect(surfaceIn(CatchDialog<void>).radius, CatchRadius.xl);

    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: CatchMenu<int>(
            items: const [CatchMenuItem(value: 1, label: 'Edit')],
          ),
        ),
      ),
    );
    expect(surfaceIn(CatchMenu<int>).radius, CatchRadius.xl);
  });

  testWidgets('a sheet has them at the top and is square at the bottom', (
    tester,
  ) async {
    await _open(
      tester,
      (context) => showCatchBottomSheet<void>(
        context: context,
        builder: (_) =>
            const CatchSheet.sections([Text('Body')], title: 'Sheet'),
      ),
    );
    expect(
      tester
          .widget<CatchPaintSurface>(
            find.descendant(
              of: find.byType(CatchSheet),
              matching: find.byType(CatchPaintSurface),
            ),
          )
          .borderRadius,
      _docked,
    );
  });

  testWidgets("the SDK's own dialogs, pickers and sheets have them too", (
    tester,
  ) async {
    final day = DateTime(2026, 11, 3);
    await _open(
      tester,
      (context) => showDialog<void>(
        context: context,
        builder: (_) => const Dialog(child: Text('Body')),
      ),
    );
    expect(_sdkCorners(tester, Dialog), {_allRound});

    await _open(
      tester,
      (context) => showDatePicker(
        context: context,
        initialDate: day,
        firstDate: day,
        lastDate: day.add(const Duration(days: 30)),
      ),
    );
    expect(_sdkCorners(tester, Dialog), {_allRound});

    await _open(
      tester,
      (context) => showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 19, minute: 30),
      ),
    );
    expect(_sdkCorners(tester, Dialog), {_allRound});

    await _open(
      tester,
      (context) => showModalBottomSheet<void>(
        context: context,
        builder: (_) => const Text('Body'),
      ),
    );
    expect(_sdkCorners(tester, BottomSheet), {_docked});
  });
}
