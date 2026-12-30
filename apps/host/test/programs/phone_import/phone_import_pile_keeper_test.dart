import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_pile_keeper.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_programmes/data/phone_contact_picker.dart';
import 'package:catch_programmes/data/phone_import_pile_store.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _NoPicker implements PhoneContactPicker {
  @override
  Future<PhoneContactPickerResult> pickContacts() async =>
      PhoneContactPickerResult(PhoneContactPickerStatus.cancelled);
}

class _CountingStorage extends MemoryCommandJournalStorage {
  int writes = 0;
  bool broken = false;

  @override
  Future<T> transact<T>(
    String key,
    T Function(Map<String, Object?> state) change,
  ) {
    writes++;
    if (broken) throw StateError('Synthetic storage failure');
    return super.transact(key, change);
  }
}

void main() {
  late _CountingStorage db;
  late PhoneImportPileStore store;

  (PhoneImportController, PhoneImportPileKeeper) open({
    String organizer = 'planner',
  }) {
    final review = PhoneImportController(picker: _NoPicker());
    final keeper = PhoneImportPileKeeper(
      review: review,
      store: store,
      accountId: 'client',
      programId: 'wedding',
      organizerId: organizer,
      weddingName: 'Synthetic wedding',
    );
    return (review, keeper);
  }

  setUp(() {
    db = _CountingStorage();
    store = PhoneImportPileStore(storage: () async => db);
    addTearDown(store.dispose);
  });

  test('changes are saved together after a pause, and come back', () {
    fakeAsync((async) {
      final (review, keeper) = open();
      keeper.open();
      async.flushMicrotasks();
      final before = db.writes;
      final id = review.addHouseholdMember(name: 'M')!;
      review
        ..rename(id, 'Mi')
        ..rename(id, 'Mira');
      async.elapse(CatchMotion.searchDebounce);
      expect(db.writes, before + 1);
      review.agreeToShare();
      keeper.close();
      review.dispose();
      async.flushMicrotasks();

      final (again, second) = open();
      second.open();
      async.flushMicrotasks();
      expect(again.entries.single.displayName, 'Mira');
      expect(again.sharingAgreed, isTrue);
      second.close();
      again.dispose();
    });
  });

  test(
    'a change just before leaving is saved, and nothing after a drop',
    () async {
      final (review, keeper) = open();
      await keeper.open();
      review.addHouseholdMember(name: 'Mira');
      keeper.close();
      review.dispose();
      await pumpEventQueue();
      expect((await store.loadAll('client')).single.left, 1);

      final (again, second) = open();
      await second.open();
      again.addHouseholdMember(name: 'Ravi');
      await second.drop();
      second.close();
      again.dispose();
      await pumpEventQueue();
      expect(await store.loadAll('client'), isEmpty);
    },
  );

  test('another planner’s pile for the wedding is not opened', () async {
    final (review, keeper) = open();
    await keeper.open();
    review.addHouseholdMember(name: 'Mira');
    await keeper.flush();
    keeper.close();
    review.dispose();
    final (other, second) = open(organizer: 'other-planner');
    await second.open();
    expect(other.entries, isEmpty);
    second.close();
    other.dispose();
  });

  test(
    'the page can say when the phone keeps nothing, and when it does again',
    () async {
      db.broken = true;
      final (review, keeper) = open();
      await keeper.open();
      expect(review.kept, isFalse);
      db.broken = false;
      review.addHouseholdMember(name: 'Mira');
      await keeper.flush();
      expect(review.kept, isTrue);
      db.broken = true;
      review.addHouseholdMember(name: 'Ravi');
      await keeper.flush();
      expect(review.kept, isFalse);
      db.broken = false;
      keeper.close();
      review.dispose();
      await pumpEventQueue();
      expect((await store.loadAll('client')).single.left, 2);
    },
  );

  test('signing out drops every pile on the phone', () async {
    final (review, keeper) = open();
    await keeper.open();
    review.addHouseholdMember(name: 'Mira');
    await keeper.flush();
    keeper.close();
    review.dispose();
    ProviderContainer signedIn(String? uid) {
      final container = ProviderContainer(
        overrides: [
          uidProvider.overrideWithValue(AsyncData(uid)),
          phoneImportPileStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);
      container.read(phoneImportSignOutProvider);
      return container;
    }

    signedIn('client');
    await pumpEventQueue();
    expect(await store.loadAll('client'), hasLength(1));
    signedIn(null);
    await pumpEventQueue();
    expect(await store.loadAll('client'), isEmpty);
  });
}
