import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const base = <String, Object?>{
    'kind': 'team',
    'maxMembers': 4,
    'holdsPlace': true,
    'open': true,
    'mine': null,
    'invited': null,
    'playing': <Object?>[],
  };

  test('reads a guest\'s own team and the one a link points to', () {
    final view = EventEntryView.fromCallableData({
      ...base,
      'mine': {
        'entryId': 'one',
        'name': 'Juniper',
        'memberNames': ['Asha', 'Dev'],
        'openPlaces': 2,
      },
      'invited': {'entryId': 'two', 'name': 'Rowan', 'openPlaces': 0},
      'playing': [
        {
          'entryId': 'three',
          'name': 'Cedar',
          'memberNames': ['Asha'],
        },
      ],
    });
    expect(view.kind, EventEntryKind.team);
    expect(view.mine?.memberNames, ['Asha', 'Dev']);
    expect(view.invited?.name, 'Rowan');
    expect(view.invited?.openPlaces, 0);
    expect(view.playing.single.name, 'Cedar');
  });

  test('coming alone has no team, and an unknown answer fails', () {
    final alone = EventEntryView.fromCallableData(base);
    expect(alone.mine, isNull);
    expect(alone.invited, isNull);
    for (final broken in [
      null,
      {...base, 'kind': 'squad'},
      {...base, 'mine': 'Juniper'},
      {
        ...base,
        'playing': ['Juniper'],
      },
    ]) {
      expect(
        () => EventEntryView.fromCallableData(broken),
        throwsFormatException,
      );
    }
  });
}
