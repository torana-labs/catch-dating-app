import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

enum _Field { name, note, distance, unknown }

const _limits = {
  _Field.name: CatchFieldLimits(required: true, maxLength: 5),
  _Field.note: CatchFieldLimits(maxLength: 40),
  _Field.distance: CatchFieldLimits(max: 100),
};
const _rupee = CatchCurrency(code: 'INR', symbol: '₹', lakhs: true);
const _yen = CatchCurrency(code: 'JPY', symbol: '¥', decimals: 0);

/// Holds a value as a screen does, and what the field reported.
class _Held<T> extends StatefulWidget {
  const _Held(this.start, this.reported, this.builder, {super.key});

  final T start;
  final List<T> reported;
  final Widget Function(T value, ValueChanged<T> onChanged) builder;

  @override
  State<_Held<T>> createState() => _HeldState<T>();
}

class _HeldState<T> extends State<_Held<T>> {
  late T _value = widget.start;

  @override
  Widget build(BuildContext context) => widget.builder(_value, (value) {
    widget.reported.add(value);
    setState(() => _value = value);
  });
}

Widget _app(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(
    body: CatchFormScope(
      limits: _limits,
      child: Form(child: child),
    ),
  ),
);

TextField _box(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField));

String _text(WidgetTester tester) => _box(tester).controller!.text;

/// Every field that says it is optional, in a form with [limits] or in none.
Widget _optionalFields(Map<Object, CatchFieldLimits>? limits) {
  final fields = Column(
    children: [
      CatchTextField(
        label: 'Note',
        value: '',
        optional: true,
        onChanged: (_) {},
      ),
      CatchPickerField(
        label: 'Place',
        text: 'Mill Hall',
        optional: true,
        onOpen: () {},
        onClear: () {},
      ),
    ],
  );
  return MaterialApp(
    theme: CatchTheme.light,
    home: Scaffold(
      body: limits == null
          ? fields
          : CatchFormScope(limits: limits, child: fields),
    ),
  );
}

void main() {
  group('"Optional"', () {
    testWidgets('marks the exception: only a form that needs something, or no '
        'form, says it', (tester) async {
      await tester.pumpWidget(_optionalFields(_limits));
      expect(find.text(' · Optional'), findsNWidgets(2));
      await tester.pumpWidget(_optionalFields(null));
      expect(find.text(' · Optional'), findsNWidgets(2));

      await tester.pumpWidget(
        _optionalFields(const {_Field.note: CatchFieldLimits(maxLength: 40)}),
      );
      expect(find.textContaining('Optional'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('optional')), findsNothing);
      expect(
        find.byTooltip('Clear Place'),
        findsOneWidget,
        reason: 'a choice can still be taken out',
      );
    });
  });

  for (final (width, scale, dropped) in [
    (390.0, 1.0, false),
    (200.0, 1.0, true),
    // Large text always stacks the two.
    (780.0, 2.0, true),
  ]) {
    testWidgets('"Optional" on a line of its own starts with the word, at '
        '$width wide and $scale times the text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: CatchTextField(
                  label: 'Where they park',
                  value: '',
                  optional: true,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      final name = tester.getRect(find.text('Where they park'));
      final qualifier = find.text(scale == 1 ? ' · Optional' : 'Optional');
      final suffix = tester.getRect(qualifier);
      if (dropped) {
        expect(suffix.top, greaterThanOrEqualTo(name.bottom));
        final word = tester.renderObject<RenderParagraph>(qualifier);
        final start = word.getOffsetForCaret(
          TextPosition(offset: scale == 1 ? 3 : 0),
          Rect.zero,
        );
        expect(suffix.left + start.dx, moreOrLessEquals(name.left));
      } else {
        expect(suffix.top, name.top);
        expect(suffix.left, name.right);
      }
    });
  }

  group('CatchTextField', () {
    testWidgets('a two-line box shows all of its example and its text at large '
        'text', (tester) async {
      const words =
          'Could you help us find a natural moment after the cooldown, when '
          'the others have gone to change?';
      for (final value in ['', words]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: CatchTheme.light,
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: 2,
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: CatchField.input(
                  key: ValueKey(value),
                  title: 'Note',
                  initialValue: value,
                  inputHint: words,
                  maxLines: 2,
                  contractExemption: 'A test.',
                ),
              ),
            ),
          ),
        );
        await pumpUi(tester);
        if (value.isEmpty) {
          final hint = tester.renderObject<RenderParagraph>(find.text(words));
          expect(hint.didExceedMaxLines, isFalse);
          expect(
            tester.getSize(find.byType(TextField)).height,
            greaterThanOrEqualTo(hint.size.height),
          );
        } else {
          final text = tester.state<EditableTextState>(
            find.byType(EditableText),
          );
          expect(
            text.widget.scrollController?.position.maxScrollExtent ?? 0,
            0,
          );
          expect(text.renderEditable.maxLines, isNull);
        }
      }
    });
    testWidgets('takes its limits from the form', (tester) async {
      final reported = <String>[];
      await tester.pumpWidget(
        _app(
          _Held(
            '',
            reported,
            (value, onChanged) => CatchTextField(
              field: _Field.name,
              label: 'Name',
              value: value,
              onChanged: onChanged,
            ),
          ),
        ),
      );
      Form.of(tester.element(find.byType(CatchTextField))).validate();
      await pumpUi(tester);
      expect(find.text('Name is required'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Lantern');
      expect(reported.last, 'Lante');
    });

    testWidgets('a name the form does not know fails', (tester) async {
      await tester.pumpWidget(
        _app(
          CatchTextField(
            field: _Field.unknown,
            label: 'Name',
            value: '',
            onChanged: (_) {},
          ),
        ),
      );
      expect(
        tester.takeException(),
        isA<AssertionError>().having(
          (error) => '${error.message}',
          'message',
          contains('_Field.unknown'),
        ),
      );
    });

    testWidgets('only an optional field says so, whatever its limits', (
      tester,
    ) async {
      final suffix = CatchCopy.english.field.label.optionalSuffix;
      for (final optional in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: CatchTheme.light,
            home: Scaffold(
              body: CatchFormScope(
                limits: {
                  _Field.name: const CatchFieldLimits(
                    required: true,
                    maxLength: 5,
                  ).whenGiven,
                  _Field.note: const CatchFieldLimits(required: true),
                },
                child: CatchTextField(
                  field: _Field.name,
                  label: 'Name',
                  optional: optional,
                  value: '',
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        );
        expect(find.text(suffix), optional ? findsOneWidget : findsNothing);
      }
    });

    testWidgets('it can\'t say it is optional and ask for an answer', (
      tester,
    ) async {
      CatchTextField field({String value = '', String? error, Object? name}) =>
          CatchTextField(
            field: name,
            label: 'First name',
            value: value,
            optional: true,
            error: error,
            onChanged: (_) {},
          );
      await tester.pumpWidget(_app(field(value: 'x', error: 'Too short')));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(_app(field(error: 'Add your first name')));
      expect(tester.takeException(), isAssertionError);
      await tester.pumpWidget(_app(field(name: _Field.name)));
      expect(tester.takeException(), isAssertionError);
    });

    testWidgets('large text cuts neither the label nor the help', (
      tester,
    ) async {
      const help = 'Guests see this on the event, on the ticket and in mail';
      for (final scale in [1.0, 2.0]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: CatchTheme.light,
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 200,
                    child: CatchTextField(
                      label: 'What people should bring along with them',
                      optional: true,
                      help: help,
                      value: '',
                      onChanged: (_) {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await pumpUi(tester);
        expect(tester.takeException(), isNull);
      }
      for (final text in tester.renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byType(CatchTextField),
          matching: find.byType(RichText),
        ),
      )) {
        expect(text.didExceedMaxLines, isFalse, reason: '${text.text}');
      }
    });

    testWidgets('a plate turns into capitals as it is typed, uncorrected', (
      tester,
    ) async {
      final typed = <String>[];
      await tester.pumpWidget(
        _app(
          CatchTextField(
            label: 'Number plate',
            value: '',
            mode: CatchTextFieldMode.capitals,
            onChanged: typed.add,
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'rj 27 ta 4512');
      expect(typed.single, 'RJ 27 TA 4512');
      expect(_box(tester).autocorrect, isFalse);
    });

    testWidgets('a secret is hidden and never corrected', (tester) async {
      await tester.pumpWidget(
        _app(
          CatchTextField(
            label: 'Access key',
            value: 'key-123',
            mode: CatchTextFieldMode.secret,
            onChanged: (_) {},
          ),
        ),
      );
      expect(_box(tester).obscureText, isTrue);
      expect(_box(tester).autocorrect, isFalse);
    });

    testWidgets('its job sets the keyboard, the capitals and the sign', (
      tester,
    ) async {
      for (final (mode, keyboard, capitals, sign) in [
        (
          CatchTextFieldMode.sentence,
          TextInputType.text,
          TextCapitalization.sentences,
          null,
        ),
        (
          CatchTextFieldMode.name,
          TextInputType.text,
          TextCapitalization.words,
          null,
        ),
        (
          CatchTextFieldMode.firstName,
          TextInputType.text,
          TextCapitalization.words,
          null,
        ),
        (
          CatchTextFieldMode.email,
          TextInputType.emailAddress,
          TextCapitalization.none,
          null,
        ),
        (
          CatchTextFieldMode.web,
          TextInputType.url,
          TextCapitalization.none,
          null,
        ),
        (
          CatchTextFieldMode.dial,
          TextInputType.phone,
          TextCapitalization.none,
          null,
        ),
        (
          CatchTextFieldMode.handle,
          TextInputType.text,
          TextCapitalization.none,
          '@',
        ),
        (
          CatchTextFieldMode.capitals,
          TextInputType.text,
          TextCapitalization.characters,
          null,
        ),
      ]) {
        await tester.pumpWidget(
          _app(
            CatchTextField(
              key: ValueKey(mode),
              label: 'Text',
              value: 'x',
              mode: mode,
              onChanged: (_) {},
            ),
          ),
        );
        final box = _box(tester);
        expect(box.keyboardType, keyboard, reason: mode.name);
        expect(box.textCapitalization, capitals, reason: mode.name);
        expect(box.decoration!.prefixText, sign, reason: mode.name);
      }
    });

    testWidgets('no onChanged locks it; an error takes the help\'s place', (
      tester,
    ) async {
      CatchTextField field({String? error, bool locked = false}) =>
          CatchTextField(
            label: 'Name',
            value: 'Quiz',
            help: 'Guests see this',
            error: error,
            onChanged: locked ? null : (_) {},
          );
      await tester.pumpWidget(_app(field(locked: true)));
      expect(_box(tester).enabled, isFalse);
      expect(find.text('Guests see this'), findsOneWidget);
      await tester.pumpWidget(_app(field(error: 'Add a name')));
      await pumpUi(tester);
      expect(_box(tester).enabled, isTrue);
      expect(find.text('Add a name'), findsOneWidget);
      expect(find.text('Guests see this'), findsNothing);
    });

    testWidgets('a line counts only its last characters', (tester) async {
      for (final (typed, counter) in [
        (59, findsNothing),
        (60, findsOneWidget),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: CatchTheme.light,
            home: Scaffold(
              body: CatchFormScope(
                limits: const {_Field.name: CatchFieldLimits(maxLength: 80)},
                child: CatchTextField(
                  key: ValueKey(typed),
                  field: _Field.name,
                  label: 'Name',
                  value: 'a' * typed,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byType(TextField));
        await pumpUi(tester);
        expect(find.textContaining('/ 80'), counter);
      }
    });

    testWidgets('a paragraph grows, takes new lines and counts while typed', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CatchTextField.paragraph(
            field: _Field.note,
            label: 'Note',
            value: 'Hello',
            onChanged: (_) {},
          ),
        ),
      );
      expect(_box(tester).minLines, 3);
      expect(_box(tester).maxLines, 6);
      expect(_box(tester).textInputAction, TextInputAction.newline);
      expect(find.text('5 / 40'), findsNothing);
      await tester.tap(find.byType(TextField));
      await pumpUi(tester);
      expect(find.text('5 / 40'), findsOneWidget);
    });
  });

  group('CatchNumberField', () {
    Widget field(List<num?> reported, {num? start, int decimals = 2}) => _app(
      _Held<num?>(
        start,
        reported,
        (value, onChanged) => CatchNumberField(
          field: _Field.distance,
          label: 'Distance',
          unit: 'km',
          decimals: decimals,
          value: value,
          onChanged: onChanged,
        ),
      ),
    );

    testWidgets('reports each new number, and nothing it refuses', (
      tester,
    ) async {
      final reported = <num?>[];
      await tester.pumpWidget(field(reported));
      // A third decimal and a letter are refused, so neither is reported.
      for (final typed in ['5', '5.', '5.2', '5.25', '5.257', '5.2x', '']) {
        await tester.enterText(find.byType(TextField), typed);
        await tester.pump();
      }
      expect(reported, [5, 5.2, 5.25, null]);
    });

    testWidgets('a half-typed decimal stays in the box', (tester) async {
      await tester.pumpWidget(field([]));
      await tester.enterText(find.byType(TextField), '5.');
      await tester.pump();
      expect(_text(tester), '5.');
    });

    testWidgets('takes no point without decimals, and a pasted grouping', (
      tester,
    ) async {
      final reported = <num?>[];
      await tester.pumpWidget(field(reported, start: 3, decimals: 0));
      expect(_text(tester), '3');
      await tester.enterText(find.byType(TextField), '3.5');
      expect(_text(tester), '3');
      await tester.enterText(find.byType(TextField), '1,48,000');
      expect(_text(tester), '148000');
      expect(reported, [148000]);
    });

    testWidgets('takes a minus only where a number may be below zero', (
      tester,
    ) async {
      for (final signed in [false, true]) {
        final reported = <num?>[];
        await tester.pumpWidget(
          _app(
            _Held<num?>(
              null,
              reported,
              (value, onChanged) => CatchNumberField(
                key: ValueKey(signed),
                label: 'Temperature',
                signed: signed,
                value: value,
                onChanged: onChanged,
              ),
            ),
          ),
        );
        expect(_box(tester).keyboardType.signed, signed);
        for (final typed in ['-', '-1', '-12', '-1-2']) {
          await tester.enterText(find.byType(TextField), typed);
          await tester.pump();
        }
        expect(_text(tester), signed ? '-12' : '');
        expect(reported, signed ? [-1, -12] : isEmpty);
      }
    });
  });

  testWidgets('a number says what may go in once its box is left', (
    tester,
  ) async {
    const limits = {
      'both': CatchFieldLimits(min: 100, max: 10000000),
      'least': CatchFieldLimits(min: 1),
      'most': CatchFieldLimits(max: 50),
    };
    Widget field(String name, {String? error, bool money = false}) =>
        MaterialApp(
          theme: CatchTheme.light,
          home: Scaffold(
            body: CatchFormScope(
              limits: limits,
              child: Column(
                children: [
                  if (money)
                    _Held<int?>(
                      null,
                      <int?>[],
                      (value, onChanged) => CatchMoneyField(
                        field: name,
                        label: 'Price',
                        currency: _rupee,
                        amount: value,
                        error: error,
                        onChanged: onChanged,
                      ),
                    )
                  else
                    _Held<num?>(
                      null,
                      <num?>[],
                      (value, onChanged) => CatchNumberField(
                        field: name,
                        label: 'Distance',
                        unit: 'km',
                        value: value,
                        error: error,
                        onChanged: onChanged,
                      ),
                    ),
                  const TextField(key: ValueKey('next')),
                ],
              ),
            ),
          ),
        );
    Future<void> leave(String typed) async {
      final box = find.descendant(
        of: find.byWidgetPredicate(
          (widget) => widget is CatchNumberField || widget is CatchMoneyField,
        ),
        matching: find.byType(TextField),
      );
      await tester.enterText(box, typed);
      await pumpUi(tester);
      expect(find.textContaining('Enter '), findsNothing, reason: 'typing');
      await tester.tap(find.byKey(const ValueKey('next')));
      await pumpUi(tester);
    }

    for (final (name, money, wrong, said, right) in [
      ('both', true, '2,00,000', 'Enter between ₹1 and ₹1,00,000', '500'),
      ('least', false, '0', 'Enter 1 km or more', '5'),
      ('most', false, '70', 'Enter 50 km or less', '40'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(field(name, money: money));
      await leave(wrong);
      expect(find.text(said), findsOneWidget, reason: name);
      await leave(right);
      expect(find.textContaining('Enter '), findsNothing, reason: name);
    }

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(field('most', error: 'Ask the venue first.'));
    await leave('70');
    expect(find.text('Ask the venue first.'), findsOneWidget);
    expect(find.textContaining('Enter '), findsNothing);
  });

  group('CatchMoneyField', () {
    Widget field(
      List<int?> reported, {
      int? start,
      CatchCurrency currency = _rupee,
    }) => _app(
      _Held<int?>(
        key: ValueKey(start),
        start,
        reported,
        (value, onChanged) => CatchMoneyField(
          label: 'Price',
          currency: currency,
          amount: value,
          onChanged: onChanged,
        ),
      ),
    );

    testWidgets('counts the smallest coin and never rounds', (tester) async {
      final reported = <int?>[];
      await tester.pumpWidget(field(reported, start: 49950));
      expect(_text(tester), '499.50');
      expect(_box(tester).decoration!.prefixText, '₹');
      for (final (typed, amount) in [
        ('0', 0),
        ('0.29', 29),
        ('1.1', 110),
        ('1000000.07', 100000007),
        ('', null),
      ]) {
        await tester.enterText(find.byType(TextField), typed);
        await tester.pump();
        expect(reported.last, amount, reason: typed);
        expect(_text(tester).replaceAll(',', ''), typed);
      }
    });

    testWidgets('groups its digits as they are typed', (tester) async {
      await tester.pumpWidget(field([], start: 1249900));
      expect(_text(tester), '12,499');
      await tester.enterText(find.byType(TextField), '148000.5');
      expect(_text(tester), '1,48,000.5');
      await tester.pumpWidget(field([], start: 148000, currency: _yen));
      expect(_text(tester), '148,000');
    });

    testWidgets(
      'the cursor keeps its place, and a deleted comma takes a digit',
      (tester) async {
        await tester.pumpWidget(field([], start: 1249900));
        Future<TextEditingValue> edit(String text, int cursor) async {
          await tester.showKeyboard(find.byType(TextField));
          tester.testTextInput.updateEditingValue(
            TextEditingValue(
              text: text,
              selection: TextSelection.collapsed(offset: cursor),
            ),
          );
          await tester.pump();
          return _box(tester).controller!.value;
        }

        // 12|,499 with a 3 typed at the bar.
        var value = await edit('123,499', 3);
        expect(value.text, '1,23,499');
        expect(value.selection.baseOffset, 4);
        // The comma before 499 deleted: the 3 goes with it.
        value = await edit('1,23499', 4);
        expect(value.text, '12,499');
        expect(value.selection.baseOffset, 2);
      },
    );

    testWidgets('a currency without coins takes no decimals', (tester) async {
      final reported = <int?>[];
      await tester.pumpWidget(field(reported, currency: _yen));
      await tester.enterText(find.byType(TextField), '500');
      expect(reported, [500]);
      await tester.enterText(find.byType(TextField), '500.5');
      expect(_text(tester), '500');
    });

    testWidgets('a change of currency keeps the amount', (tester) async {
      await tester.pumpWidget(field([], start: 500));
      expect(_text(tester), '5');
      await tester.pumpWidget(field([], start: 500, currency: _yen));
      expect(_text(tester), '500');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a phone field is one box: digits, a chip, one label', (
    tester,
  ) async {
    final heard = <String>[];
    Widget field({String? error, bool locked = false, double scale = 1}) =>
        _app(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: SizedBox(
                width: 320,
                child: CatchPhoneField(
                  label: 'Phone',
                  number: '',
                  dialCode: '+91',
                  country: 'IN',
                  countries: const [
                    CatchSelectionMenuItem(value: 'IN', label: 'India (+91)'),
                  ],
                  countryLabel: 'Country code',
                  error: error,
                  onChanged: locked ? null : heard.add,
                  onCountry: (_) {},
                ),
              ),
            ),
          ),
        );
    await tester.pumpWidget(field());
    final chip = find.byType(CatchFieldCountryCodePicker);
    // It keeps the room round itself that a text field does.
    expect(
      tester.getTopLeft(find.text('Phone')).dy -
          tester.getTopLeft(find.byType(CatchPhoneField)).dy,
      CatchFieldTokens.boxRowVerticalPadding,
    );
    expect(
      tester.getCenter(chip).dy,
      closeTo(tester.getCenter(find.byType(TextField)).dy, 1),
    );
    await tester.enterText(find.byType(TextField), '98000 00-003');
    expect(heard, ['9800000003']);

    await tester.pumpWidget(field(locked: true, error: 'Not a number'));
    expect(_box(tester).enabled, isFalse);
    expect(tester.widget<CatchFieldCountryCodePicker>(chip).onChanged, isNull);
    expect(find.text('Not a number'), findsOneWidget);

    await tester.pumpWidget(field(scale: 2));
    await pumpUi(tester);
    expect(
      tester.getTopLeft(find.byType(TextField)).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(chip).dy - 1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new value from above reaches the box inside a form', (
    tester,
  ) async {
    Widget field(String value) =>
        _app(CatchTextField(label: 'Name', value: value, onChanged: (_) {}));
    await tester.pumpWidget(field(''));
    await tester.pumpWidget(field('Lantern'));
    expect(tester.takeException(), isNull);
    expect(_text(tester), 'Lantern');
    await tester.pump();
    final box = find.byType(FormField<String>);
    expect(tester.state<FormFieldState<String>>(box).value, 'Lantern');
  });

  testWidgets('a section draws no line and no box around fields', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CatchSection(
          title: 'Details',
          children: [
            CatchTextField(label: 'Name', value: '', onChanged: (_) {}),
            CatchNumberField(label: 'Distance', value: 5, onChanged: (_) {}),
            CatchMoneyField(
              label: 'Price',
              currency: _rupee,
              amount: 0,
              onChanged: (_) {},
            ),
          ],
        ),
      ),
    );
    expect(find.byType(CatchDivider), findsNothing);
    expect(find.byType(CatchSectionSurface), findsNothing);
  });

  testWidgets('a stepper field takes its bounds and words from above', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final reported = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: CatchFormScope(
            limits: const {_Field.name: CatchFieldLimits(min: 1, max: 1000)},
            child: Center(
              child: _Held(
                999,
                reported,
                (value, onChanged) => CatchStepperField(
                  field: _Field.name,
                  title: 'Places',
                  value: value,
                  onChanged: onChanged,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel('More places'));
    await pumpUi(tester);
    await tester.tap(find.bySemanticsLabel('More places'));
    await pumpUi(tester);
    expect(reported, [1000]);
    expect(find.bySemanticsLabel('Fewer places'), findsOneWidget);
    semantics.dispose();
  });
}
