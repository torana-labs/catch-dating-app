import 'package:catch_host_app/people/add_person_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a number is sent once with its country code, however it was typed', () {
    for (final (dialCode, number, sent) in [
      ('+91', '9876543210', '+919876543210'),
      ('+91', '919876543210', '+919876543210'),
      ('+91', '09876543210', '+919876543210'),
      ('+1', '14155550123', '+14155550123'),
      ('+1', '4155550123', '+14155550123'),
      ('+44', '447911123456', '+447911123456'),
      ('+44', '07911123456', '+447911123456'),
      ('+39', '0612345678', '+390612345678'),
      ('+91', '', null),
    ]) {
      final draft = HostPersonDraft.of().copyWith(
        phone: (dialCode: dialCode, number: number),
      );
      expect(draft.sentPhone, sent, reason: '$dialCode $number');
      expect(draft.phoneReady, isTrue, reason: '$dialCode $number');
    }
  });

  test('someone stored opens as they are, and sends the same back', () {
    final draft = HostPersonDraft.of(
      name: ' Maya ',
      phone: '+447911123456',
      email: 'MAYA@example.com',
    );
    expect(draft.phone, (dialCode: '+44', number: '7911123456'));
    expect(draft.sentPhone, '+447911123456');
    expect(draft.sentName, 'Maya');
    expect(draft.sentEmail, 'maya@example.com');
    expect(draft.sentNote, isNull);
  });
}
