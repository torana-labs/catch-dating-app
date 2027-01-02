import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/whole_phone_field.dart';
import 'package:catch_platform/phone/whole_phone_number.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  ),
);

void main() {
  setUpAll(loadCatchTestFonts);

  test('the code goes in front once, however the number was typed', () {
    String number(String typed, [String dialCode = '+91']) =>
        wholePhoneNumber(dialCode: dialCode, typed: typed);
    expect(number('98000 00003'), '+919800000003');
    expect(number('+91 98000 00003'), '+919800000003');
    expect(number('09800000003'), '+919800000003');
    // A ten-digit Indian number may itself start with 91.
    expect(number('9198000000'), '+919198000000');
    expect(number('7400 000003', '+44'), '+447400000003');
    expect(number('0412 345 678', '+61'), '+61412345678');
    expect(number('1 212 555 0100', '+1'), '+12125550100');
    expect(number('+1 (555) 010-0123', '+1'), '+15550100123');
    expect(number('555 010 0123', '+1'), '+15550100123');
    expect(number('06 12 34 56 78', '+33'), '+33612345678');
    expect(number('44 7400 000003', '+44'), '+447400000003');
    expect(number('0044 7400 000003', '+44'), '+447400000003');
    expect(number('0044 7400 000003'), '+447400000003');
    expect(number('066 12 34 56', '+241'), '+24166123456');
    expect(number('98510 00003', '+977'), '+9779851000003');
    // An Italian number keeps its zero abroad.
    expect(number('06 1234 5678', '+39'), '+390612345678');
    expect(number(''), '');
  });

  test('a number is optional but never half of one', () {
    expect(emptyOrWholePhone(''), isTrue);
    expect(emptyOrWholePhone('+919800000003'), isTrue);
    expect(emptyOrWholePhone('+919800'), isFalse);
    expect(emptyOrWholePhone('+12125550100'), isTrue);
    expect(emptyOrWholePhone('+1212555'), isFalse);
    // Toll-free in India.
    expect(emptyOrWholePhone('+9118001234567'), isTrue);
    // An American number pasted under India's code is not one of those.
    expect(emptyOrWholePhone('+9118575550100'), isFalse);
    // A British number pasted under India's code.
    expect(emptyOrWholePhone('+91447400000003'), isFalse);
  });

  testWidgets('a short number says so once left', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var phone = '';
    await _pump(
      tester,
      Column(
        children: [
          WholePhoneField(
            key: const ValueKey('phone'),
            label: 'Phone',
            onChanged: (value) => phone = value,
          ),
          Focus(focusNode: focus, child: const SizedBox.square(dimension: 10)),
        ],
      ),
    );
    expect(find.text('+91'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('phone')), '9800');
    await tester.pump();
    expect(phone, '+919800');
    expect(find.text('Enter the full phone number.'), findsNothing);
    focus.requestFocus();
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('full phone number'), findsOneWidget);
  });

  testWidgets('a saved number opens under its own country', (tester) async {
    final reported = <String>[];
    await _pump(
      tester,
      WholePhoneField(
        key: const ValueKey('phone'),
        label: 'Phone',
        phone: '+447400000003',
        onChanged: reported.add,
      ),
    );
    expect(find.text('+44'), findsOneWidget);
    expect(find.text('7400000003'), findsOneWidget);
    // Opening a guest never rewrites their number.
    expect(reported, isEmpty);
    await tester.enterText(find.byKey(const ValueKey('phone')), '7400000004');
    expect(reported, ['+447400000004']);
  });

  testWidgets('a pasted number brings its own country', (tester) async {
    final reported = <String>[];
    await _pump(
      tester,
      WholePhoneField(label: 'Phone', onChanged: reported.add),
    );
    await tester.enterText(find.byType(TextField), '+44 (7400) 000-003');
    await tester.pump();
    expect(reported, ['+447400000003']);
    expect(find.text('+44'), findsOneWidget);
    expect(find.text('7400000003'), findsOneWidget);
  });

  testWidgets('a number kept without its code waits under the given one', (
    tester,
  ) async {
    final reported = <String>[];
    Widget field(String phone) => WholePhoneField(
      label: 'Phone',
      phone: phone,
      dialCode: '+44',
      onChanged: reported.add,
    );
    await _pump(tester, field('7400 000003'));
    expect(find.text('7400000003'), findsOneWidget);
    expect(reported, isEmpty);
    // Changes thrown away come back as a new number.
    await _pump(tester, field('+919800000003'));
    expect(find.text('+91'), findsOneWidget);
    expect(find.text('9800000003'), findsOneWidget);
    // Half a number that comes back from a draft says so at once.
    await _pump(tester, field('+9198000'));
    expect(find.text('Enter the full phone number.'), findsOneWidget);
  });

  testWidgets('a kept number the page takes as it is, is judged only once it '
      'is changed', (tester) async {
    final reported = <String>[];
    await _pump(
      tester,
      WholePhoneField(
        label: 'Phone',
        phone: '1800 22',
        mayStay: true,
        onChanged: reported.add,
      ),
    );
    final box = find.byType(TextField);
    Future<void> leave() async {
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.pump();
    }

    await tester.tap(box);
    await tester.pump();
    await leave();
    expect(find.text('Enter the full phone number.'), findsNothing);
    await tester.enterText(box, '180');
    await leave();
    expect(find.text('Enter the full phone number.'), findsOneWidget);
    // Typed back, it is the kept number again.
    await tester.enterText(box, '180022');
    expect(reported.last, '1800 22');
  });
}
