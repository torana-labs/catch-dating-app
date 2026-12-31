import 'dart:convert';

import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_programmes/data/phone_import_pile_store.dart';
import 'package:catch_programmes/domain/phone_contact.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_programmes/domain/phone_import_pile.dart';
import 'package:flutter_test/flutter_test.dart';

const _key = 'phone_import_piles';
final _today = DateTime(2026, 12, 31, 9);

void main() {
  late MemoryCommandJournalStorage db;
  late DateTime now;
  late PhoneImportPileStore store;

  PhoneImportPile pile({
    String account = 'client',
    String program = 'wedding',
    List<PhoneImportEntry>? entries,
    Set<String> added = const {'added-reference'},
  }) => PhoneImportPile(
    accountId: account,
    programId: program,
    organizerId: 'planner',
    weddingName: 'Synthetic wedding',
    savedAt: now,
    sharingAgreed: true,
    addedIds: added,
    entries:
        entries ??
        [
          PhoneImportEntry(
            id: 'entry-reference',
            displayName: 'Synthetic guest',
            originalName: 'Synthetic original',
            numbers: const [
              PhoneContactNumber(value: '202-555-0100', label: 'Mobile'),
              PhoneContactNumber(value: '+12025550101'),
            ],
            selectedPhone: '202-555-0100',
            reviewedInternationalPhone: '+1 202 555 0100',
            household: 'Synthetic household',
            familySide: PhoneImportFamilySide.partnerTwo,
            issue: 'Synthetic refusal',
          ),
          PhoneImportEntry(
            id: 'manual-reference',
            displayName: 'Synthetic child',
            numbers: const [],
            source: PhoneImportEntrySource.manualHouseholdMember,
          ),
        ],
  );

  setUp(() {
    db = MemoryCommandJournalStorage();
    now = _today;
    store = PhoneImportPileStore(storage: () async => db, now: () => now);
    addTearDown(store.dispose);
  });

  test('a pile comes back as it was left', () async {
    final saved = pile();
    await store.save(saved);
    final read = (await store.load('client', 'wedding'))!;
    expect(jsonEncode(read.toJson()), jsonEncode(saved.toJson()));
    expect((read.left, read.total), (2, 3));
    expect(read.sharingAgreed, isTrue);
    expect(read.entries.first.issue, 'Synthetic refusal');
  });

  test('weddings keep their own piles, and an empty one goes', () async {
    await store.save(pile());
    await store.save(pile(program: 'other-wedding'));
    expect(await store.loadAll('client'), hasLength(2));
    await store.save(pile(entries: [], added: {}));
    expect(
      [for (final left in await store.loadAll('client')) left.programId],
      ['other-wedding'],
    );
    await store.remove('client', 'other-wedding');
    expect(await db.readRaw(_key), '{}');
  });

  test(
    'a pile left alone for 30 days goes; using it starts the days again',
    () async {
      await store.save(pile());
      now = _today.add(const Duration(days: 30));
      expect(await store.load('client', 'wedding'), isNotNull);
      now = _today.add(const Duration(days: 30, minutes: 1));
      expect(await store.loadAll('client'), isEmpty);
      expect(await db.readRaw(_key), '{}');
    },
  );

  test('signing out, or another account, leaves nothing behind', () async {
    await store.save(pile());
    await store.clear();
    expect(await db.readRaw(_key), '{}');

    await store.save(pile());
    expect(await store.loadAll('other'), isEmpty);
    expect(await store.loadAll('client'), isEmpty);
    expect(await db.readRaw(_key), '{}');
  });

  test('what this version cannot read starts over', () async {
    await db.transact(_key, (state) {
      state.addAll({
        'version': 1,
        'accountId': 'client',
        'piles': [
          {'programId': 'wedding'},
          pile(program: 'readable').toJson(),
        ],
      });
    });
    expect(
      [for (final read in await store.loadAll('client')) read.programId],
      ['readable'],
    );
    await db.transact(_key, (state) => state['version'] = 2);
    expect(await store.loadAll('client'), isEmpty);
  });

  test('says so when the phone cannot keep them, and tells who listens when it '
      'does', () async {
    final broken = PhoneImportPileStore(
      storage: () async => throw StateError('Synthetic storage failure'),
    );
    addTearDown(broken.dispose);
    await expectLater(
      broken.save(pile()),
      throwsA(isA<BackendOperationException>()),
    );
    final piles = <int>[];
    final sub = store.watchAll('client').listen((all) => piles.add(all.length));
    addTearDown(sub.cancel);
    await pumpEventQueue();
    await store.save(pile());
    await pumpEventQueue();
    await store.remove('client', 'wedding');
    await pumpEventQueue();
    expect(piles, [0, 1, 0]);
  });
}
