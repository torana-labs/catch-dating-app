import 'package:catch_kernel/phone_display.dart';
import 'package:test/test.dart';

void main() {
  test('a stored number is spaced the way it is read', () {
    expect(phoneForReading('+919820000010'), '+91 98200 00010');
    expect(phoneForReading('+12025550143'), '+1 202 555 0143');
    expect(phoneForReading('+9779800000010'), '+977 980 000 0010');
  });

  test('anything else stays as it is', () {
    for (final value in ['+4912345', '+91 98200 00010', 'a@b.example', '']) {
      expect(phoneForReading(value), value);
    }
  });
}
