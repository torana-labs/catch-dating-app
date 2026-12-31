import 'package:catch_test_support/practice_backend/app_screens.dart';
import 'package:flutter_test/flutter_test.dart';

import 'consumer_screens.dart';

void main() => test('the sweep opens every view an address can name', () {
  expect(
    unsweptViews(
      app: 'apps/consumer/lib',
      sweep: 'apps/consumer/test/screens/consumer_screens.dart',
      views: consumerViews,
    ),
    isEmpty,
  );
});
