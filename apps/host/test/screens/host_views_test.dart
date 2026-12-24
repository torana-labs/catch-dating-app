import 'package:catch_test_support/practice_backend/app_screens.dart';
import 'package:flutter_test/flutter_test.dart';

import 'host_screens.dart';

void main() => test('the sweep opens every view an address can name', () {
  expect(
    unsweptViews(
      app: 'apps/host/lib',
      sweep: 'apps/host/test/screens/host_screens.dart',
      views: hostViews,
    ),
    isEmpty,
  );
});
