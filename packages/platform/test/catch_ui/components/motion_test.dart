import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('CatchField input omits AnimatedSize under reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: CatchField.input(
              copy: catchFieldCopy(AppLocalizationsEn()),
              title: 'Why Catch?',
              maxLines: 5,
            ),
          ),
        ),
      ),
    );

    expect(
      find.descendant(
        of: find.byType(CatchField),
        matching: find.byType(AnimatedSize),
      ),
      findsNothing,
    );
  });

  testWidgets('CatchField explicit-save expansion animates before focus', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'Catch me if you can');
    addTearDown(controller.dispose);
    var expanded = false;
    late void Function(bool value) setExpanded;

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, setState) {
            setExpanded = (value) => setState(() => expanded = value);
            return Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: 360,
                child: CatchField.inputActions(
                  copy: catchFieldCopy(AppLocalizationsEn()),
                  icon: CatchIcons.quote,
                  title: 'A perfect event with me looks like...',
                  controller: controller,
                  open: expanded,
                  onOpenChanged: setExpanded,
                  meta: const Text('19 / 300'),
                  onCancel: () => setExpanded(false),
                  onSubmit: () {},
                ),
              ),
            );
          },
        ),
      ),
    );

    final field = find.byType(CatchField);
    final collapsedHeight = tester.getSize(field).height;
    final anchoredTop = tester.getTopLeft(field).dy;
    final inputElement = tester.element(find.byType(TextField));

    setExpanded(true);
    await tester.pump();
    expect(_typing(tester, controller), isFalse);
    await tester.pump(
      Duration(milliseconds: CatchMotion.base.inMilliseconds ~/ 2),
    );
    expect(_typing(tester, controller), isFalse);
    final midpointHeight = tester.getSize(field).height;
    expect(midpointHeight, greaterThan(collapsedHeight));
    expect(tester.element(find.byType(TextField)), same(inputElement));
    final midpointSlide = tester.widget<Transform>(
      find.byKey(const ValueKey('catch-field-control-slide')),
    );
    expect(midpointSlide.transform.getTranslation().y, inExclusiveRange(0, 8));

    await tester.pump(
      Duration(milliseconds: CatchMotion.base.inMilliseconds ~/ 2),
    );
    expect(_typing(tester, controller), isFalse);
    await pumpFeatureUi(tester);
    expect(_typing(tester, controller), isTrue);
    expect(tester.element(find.byType(TextField)), same(inputElement));
    final expandedHeight = tester.getSize(field).height;
    expect(midpointHeight, lessThan(expandedHeight));
    expect(tester.getTopLeft(field).dy, anchoredTop);

    setExpanded(false);
    await tester.pump();
    await tester.pump(
      Duration(milliseconds: CatchMotion.base.inMilliseconds ~/ 2),
    );
    final collapsingHeight = tester.getSize(field).height;
    expect(collapsingHeight, greaterThan(collapsedHeight));
    expect(collapsingHeight, lessThan(expandedHeight));

    await tester.pump(
      Duration(milliseconds: CatchMotion.base.inMilliseconds ~/ 2),
    );
    await tester.pump();
    expect(tester.getSize(field).height, collapsedHeight);
    expect(tester.getTopLeft(field).dy, anchoredTop);
    expect(tester.takeException(), isNull);
  });
}

bool _typing(WidgetTester tester, TextEditingController controller) => tester
    .widget<EditableText>(
      find.byWidgetPredicate(
        (widget) => widget is EditableText && widget.controller == controller,
      ),
    )
    .focusNode
    .hasFocus;

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  );
}
