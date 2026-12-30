import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads a tournament and says what is on, next and running late', () {
    final board = matchBoard();
    expect(board.onNow.map((contest) => contest.resourceUnitId), [
      'court-1',
      'court-3',
    ]);
    expect(board.upNext.first.sideEntryIds, ['otters', 'biscuits']);
    expect(board.minutesLeft(board.onNow.first, contestFixtureNow), -6);
    expect(board.minutesLeft(board.onNow.last, contestFixtureNow), 3);
    expect(board.minutesLeft(board.upNext.first, contestFixtureNow), isNull);
    expect(board.placeOf(board.onNow.last), 'Court 3');
    expect(board.hasBegun, isTrue);
    expect(matchBoard(begun: false).hasBegun, isFalse);
    expect(
      board.contests.where((contest) => contest.status.isOver).length,
      3,
      reason: 'the server says "final"',
    );
    expect(board.decides([11, 11]), isFalse);
    expect(board.decides([11, 9]), isTrue);
  });

  test('puts the final last and third place on its own', () {
    final board = matchBoard();
    expect(
      board.knockoutRounds.map((round) => round.map((contest) => contest.id)),
      [
        ['semi-1', 'semi-2'],
        ['final'],
      ],
    );
    expect(board.thirdPlace?.id, 'third');
  });

  test('counts the turns before one, and ranks once marks are out', () {
    final board = turnBoard();
    expect(board.hasTurns, isTrue);
    expect(board.turnsBefore(board.upNext.last), 2);
    expect(board.finalPlaces, isEmpty);
    final revealed = turnBoard(revealed: true);
    expect(revealed.revealed, isTrue);
    expect(revealed.finalPlaces.first.entryId, 'compass');
    expect(revealed.contests.first.scores, [7.5]);
  });

  test('half a board never shows', () {
    for (final field in ['contests', 'entries', 'startsAtMillis']) {
      expect(
        () => EventContestBoard.fromData(matchBoardData()..remove(field)),
        throwsFormatException,
      );
    }
    expect(
      () => EventContestMark.fromData(const {'entryId': 'lantern'}),
      throwsFormatException,
    );
  });
}
