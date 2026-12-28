import 'dart:async';

import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late StreamController<int> source;
  late bool open;
  final numbers = StreamProvider.autoDispose<int>((ref) {
    open = true;
    ref.onDispose(() => open = false);
    return source.stream;
  });
  final reader = Provider<Ref>((ref) => ref);

  setUp(() {
    source = StreamController<int>();
    open = false;
  });
  tearDown(() => source.close());

  test('waits for a stream nobody watches, then lets it go', () async {
    final container = ProviderContainer.test();
    final value = container.read(reader).readFirstValue(numbers.future);
    await pumpEventQueue();
    expect(open, isTrue);
    source.add(7);
    expect(await value, 7);
    await pumpEventQueue();
    expect(open, isFalse);
  });

  test("passes on the stream's own error", () async {
    final container = ProviderContainer.test(retry: (_, _) => null);
    final value = container.read(reader).readFirstValue(numbers.future);
    final failed = expectLater(value, throwsStateError);
    source.addError(StateError('offline'));
    await failed;
  });

  testWidgets('a widget reads the same way', (tester) async {
    late WidgetRef widgetRef;
    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) {
            widgetRef = ref;
            return const SizedBox();
          },
        ),
      ),
    );
    final value = widgetRef.readFirstValue(numbers.future);
    await tester.pump();
    source.add(3);
    await tester.pump();
    expect(await value, 3);
  });
}
