import 'package:catch_host_app/programs/planner/program_phone.dart';
import 'package:catch_host_app/programs/planner/widgets/program_invite_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_phone_field.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../planner_test_pump.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  test('the code goes in front once, however the number was typed', () {
    String number(String typed, [String dialCode = '+91']) =>
        programPhoneNumber(dialCode: dialCode, typed: typed);
    expect(number('98000 00003'), '+919800000003');
    expect(number('+91 98000 00003'), '+919800000003');
    expect(number('09800000003'), '+919800000003');
    expect(number('+1 (555) 010-0123', '+1'), '+15550100123');
    expect(number('1 555 010 0123', '+1'), '+15550100123');
    expect(number('555 010 0123', '+1'), '+15550100123');
    // A ten-digit Indian number may itself start with 91.
    expect(number('9198000000'), '+919198000000');
    expect(number('7400 000003', '+44'), '+447400000003');
    expect(number(''), '');
  });

  test('a number is optional but never half of one', () {
    expect(programPhoneReady(''), isTrue);
    expect(programPhoneReady('+919800000003'), isTrue);
    expect(programPhoneReady('+919800'), isFalse);
    // A British number pasted under India's code.
    expect(programPhoneReady('+91447400000003'), isFalse);
  });

  testWidgets('a short number says so once left', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var phone = '';
    await pumpPlannerBody(
      tester,
      Column(
        children: [
          ProgramPhoneField(
            inputKey: const ValueKey('phone'),
            title: 'Phone',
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
    expect(find.text('Enter the full mobile number.'), findsNothing);
    focus.requestFocus();
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('full mobile number'), findsOneWidget);
  });

  testWidgets('a saved number opens under its own country', (tester) async {
    final reported = <String>[];
    await pumpPlannerBody(
      tester,
      ProgramPhoneField(
        inputKey: const ValueKey('phone'),
        title: 'Phone',
        initialPhone: '+447400000003',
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

  testWidgets('an invite needs a name and a whole number', (tester) async {
    await pumpPlannerBody(
      tester,
      HostProgramInviteSheet(onSave: (_) async => null),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(ProgramPhoneField), findsOneWidget);
  });
}
