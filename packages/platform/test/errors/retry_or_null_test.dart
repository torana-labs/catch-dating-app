import 'package:catch_platform/errors/retry_or_null.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('returns the first success without waiting', () async {
    var calls = 0;
    final value = await retryOrNull(() async {
      calls += 1;
      return 'link';
    });
    expect(value, 'link');
    expect(calls, 1);
  });

  test('waits 250 ms then 500 ms between tries, then gives up', () {
    fakeAsync((async) {
      final calledAt = <Duration>[];
      String? result = 'unset';
      retryOrNull<String>(() async {
        calledAt.add(async.elapsed);
        throw StateError('not ready');
      }).then((value) => result = value);
      async.elapse(const Duration(seconds: 2));
      expect(calledAt, const [
        Duration.zero,
        Duration(milliseconds: 250),
        Duration(milliseconds: 750),
      ]);
      expect(result, isNull);
    });
  });

  test('stops once a later try succeeds', () async {
    var calls = 0;
    final value = await retryOrNull(() async {
      calls += 1;
      if (calls < 2) throw StateError('not ready');
      return calls;
    }, step: Duration.zero);
    expect(value, 2);
    expect(calls, 2);
  });
}
