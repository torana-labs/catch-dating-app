import 'dart:async';

import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'another write waits for the one before and has its own result',
    () async {
      final writes = WritesInTurn<String>();
      final first = Completer<String>();
      final sent = <String>[];
      Future<String> write(String value, Future<String> answer) =>
          writes.run(() {
            sent.add(value);
            return answer;
          }, action: value);

      final one = write('one', first.future);
      final again = write('one', Future.value('never asked'));
      final two = write('two', Future.value('two'));
      await pumpEventQueue();
      expect(identical(one, again), isTrue);
      expect(sent, ['one']);

      first.complete('one');
      expect(await one, 'one');
      expect(await two, 'two');
      expect(sent, ['one', 'two']);
    },
  );

  test('going back to the first choice is a write of its own', () async {
    final writes = WritesInTurn<void>();
    final sent = <bool>[];
    Future<void> set(bool on) =>
        writes.run(() async => sent.add(on), action: on);
    await Future.wait([set(true), set(false), set(true)]);
    expect(sent, [true, false, true]);
  });

  test('a failure stays with its own write, and can be tried again', () async {
    final writes = WritesInTurn<int>();
    final failing = writes.run(
      () async => throw StateError('offline'),
      action: 1,
    );
    final next = writes.run(() async => 2, action: 2);
    await expectLater(failing, throwsStateError);
    expect(await next, 2);
    expect(await writes.run(() async => 1, action: 1), 1);
  });
}
