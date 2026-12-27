import 'package:catch_platform/device/qr_picture.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a picture gives the first code that has text', () {
    expect(firstQrText(null), isNull);
    expect(firstQrText(const []), isNull);
    expect(firstQrText(const [null, '', 'first', 'second']), 'first');
  });
}
