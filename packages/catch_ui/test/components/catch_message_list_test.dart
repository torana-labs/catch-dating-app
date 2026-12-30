import 'dart:async';

import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

Widget _list(
  List<int> messages, {
  CatchMessageListController? controller,
  Widget? header,
  List<(int, int?, int?)>? seen,
}) => MaterialApp(
  home: SizedBox(
    width: 400,
    height: 300,
    child: CatchMessageList<int>(
      messages: messages,
      controller: controller,
      header: header,
      itemBuilder: (context, message, older, newer) {
        seen?.add((message, older, newer));
        return SizedBox(
          key: ValueKey<int>(message),
          height: 40,
          child: Text('m$message'),
        );
      },
    ),
  ),
);

void main() {
  testWidgets('the newest message sits at the bottom', (tester) async {
    await tester.pumpWidget(_list([1, 2, 3]));
    final newest = tester.getRect(find.text('m3'));
    final oldest = tester.getRect(find.text('m1'));
    expect(newest.top, greaterThan(oldest.top));
  });

  testWidgets('each message is built with the ones either side in time', (
    tester,
  ) async {
    final seen = <(int, int?, int?)>[];
    await tester.pumpWidget(_list([1, 2, 3], seen: seen));
    expect(
      seen,
      containsAll(<(int, int?, int?)>[(1, null, 2), (2, 1, 3), (3, 2, null)]),
    );
  });

  testWidgets('the header sits above the oldest message', (tester) async {
    await tester.pumpWidget(_list([1, 2], header: const Text('earlier')));
    expect(
      tester.getRect(find.text('earlier')).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('m1')).top),
    );
  });

  testWidgets('the controller knows when the reader leaves the newest and '
      'brings them back', (tester) async {
    final controller = CatchMessageListController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _list([for (var i = 0; i < 40; i++) i], controller: controller),
    );
    expect(controller.atNewest.value, isTrue);

    await tester.drag(find.text('m39'), const Offset(0, 300));
    await pumpUi(tester);
    expect(controller.atNewest.value, isFalse);

    unawaited(controller.showNewest());
    await pumpUi(tester);
    expect(controller.offset, 0);
    expect(controller.atNewest.value, isTrue);
  });

  test('showNewest does nothing while the list is off screen', () async {
    final controller = CatchMessageListController();
    addTearDown(controller.dispose);
    await controller.showNewest();
    expect(controller.atNewest.value, isTrue);
  });
}
