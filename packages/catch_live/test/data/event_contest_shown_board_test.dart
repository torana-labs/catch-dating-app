import 'dart:async';

import 'package:catch_live/data/event_contest_repository.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers each new listener with the next of [reads].
class _Boards extends EventContestRepository {
  _Boards(this.reads) : super(_Unused(), _Unused());

  final List<Stream<EventContestBoard?>> reads;
  int asked = 0;

  @override
  Stream<EventContestBoard?> watchBoard(String eventId) => reads[asked++];
}

class _Unused extends Fake implements FirebaseFirestore, FirebaseFunctions {}

Stream<EventContestBoard?> _fails(String code) => Stream.error(
  BackendOperationException(
    code: code,
    message: 'No',
    context: const BackendErrorContext(
      service: BackendService.firestore,
      action: 'load event matches',
    ),
  ),
);

void main() {
  test('a refused guest is let in once the host shows the board', () {
    fakeAsync((async) {
      final boards = _Boards([
        _fails('backend-permission-denied'),
        Stream.value(matchBoard()),
      ]);
      final seen = <bool>[];
      boards.watchShownBoard('event-1').listen((board) {
        seen.add(board != null);
      });
      async.flushMicrotasks();
      expect(seen, [false]);
      async.elapse(const Duration(seconds: 20));
      expect(seen, [false, true]);
    });
  });

  test('a board still in draft counts as not shown', () async {
    final boards = _Boards([Stream.value(matchBoard(shown: false))]);
    expect(await boards.watchShownBoard('event-1').first, isNull);
  });

  test('any other failure reaches the screen', () {
    expect(
      _Boards([_fails('backend-unavailable')]).watchShownBoard('event-1'),
      emitsError(isA<BackendOperationException>()),
    );
  });
}
