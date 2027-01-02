import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/live/assistance/event_assistance_accountability_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_controller.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_provider.dart';
import 'package:catch_live/data/event_group_duty_repository.dart';
import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_live/domain/event_group_duties.dart';
import 'package:catch_test_support/event_success/event_assistance_checkpoint_fixtures.dart';
import 'package:catch_test_support/event_success/event_group_duty_fixtures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

/// A staff member's reviews come from their own board, which is no listener:
/// every read asks the server.
void main() {
  late _Board board;
  late ProviderContainer container;
  final group = groupDutyScope();
  final checkpoint = EventAssistanceCheckpointScope(
    group: group,
    checkpoint: checkpointScope.checkpoint,
  );

  setUp(() {
    board = _Board();
    container = ProviderContainer(
      overrides: [
        uidProvider.overrideWith((_) => Stream.value(groupDutyStaff)),
        eventGroupDutyRepositoryProvider.overrideWith((_) => board),
      ],
    );
    addTearDown(container.dispose);
  });

  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await container.pump();
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
  }

  for (final (name, review) in <(String, ProviderBase<AsyncValue<Object?>>)>[
    ('departure', eventAssistanceDepartureProvider(group)),
    ('checkpoint', eventAssistanceCheckpointProvider(checkpoint)),
    (
      'visit',
      eventAssistanceAccountabilityProvider(
        EventAssistanceAccountabilityScope(group: group, attendeeId: 'guest-1'),
      ),
    ),
  ]) {
    test('an open $name review reads the staff board once', () async {
      container.listen(review, (_, _) {});
      await settle();
      expect(container.read(review).hasValue, isTrue);
      await settle();
      expect(board.reads, 1);
    });
  }

  test('reloading an opened report reads the staff board again', () async {
    final query = eventAssistanceCheckpointProvider(checkpoint);
    final owner = eventAssistanceCheckpointControllerProvider(checkpoint);
    container
      ..listen(query, (_, _) {})
      ..listen(owner, (_, _) {});
    await settle();
    final review = container.read(query).requireValue;
    container.read(owner.notifier)
      ..open(review)
      ..reload();
    await settle();
    expect(board.reads, 2);
    expect(review.isCurrent, isFalse);
    expect(container.read(query).requireValue.isCurrent, isTrue);
  });
}

class _Board extends Fake implements EventGroupDutyRepository {
  int reads = 0;

  @override
  Future<EventGroupDuties> read(EventGroupDutyRead read) async {
    reads++;
    return groupDuties(groups: [groupDutyWire(withCheckpoint: true)]);
  }
}
