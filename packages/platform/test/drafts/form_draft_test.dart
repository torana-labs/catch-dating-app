import 'package:catch_platform/drafts/form_draft_controller.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/drafts/form_draft_store.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/persistence/on_device_storage_provider.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _User extends Fake implements User {
  @override
  String get uid => 'me';
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User? get currentUser => _User();
}

class _Form extends ConsumerStatefulWidget {
  const _Form(this.name, {super.key});

  final String name;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> with FormDraftKeeping {
  String text = '';

  @override
  Map<String, Object?>? get draftValues => text.isEmpty ? null : {'text': text};

  @override
  void restoreDraft(Map<String, Object?> values) => setState(() {
    if (values['text'] case final String kept) text = kept;
  });

  void type(String value) {
    setState(() => text = value);
    keepDraft();
  }

  @override
  Widget build(BuildContext context) {
    watchDraft(widget.name);
    return Text(text, textDirection: TextDirection.ltr);
  }
}

void main() {
  group('the store', () {
    late DateTime now;
    late FormDraftStore store;

    setUp(() {
      final db = MemoryCommandJournalStorage();
      now = DateTime(2026, 11, 3, 9);
      store = FormDraftStore(() async => db, now: () => now);
    });

    Future<Map<String, Object?>?> load(String form, {String account = 'me'}) =>
        store.load(account: account, form: form);
    Future<void> save(String form, String text, {String account = 'me'}) =>
        store.save(account: account, form: form, values: {'text': text});

    test('keeps each form apart until it is removed', () async {
      await save('one', 'first');
      await save('two', 'second');
      expect(await load('one'), {'text': 'first'});
      await store.remove(account: 'me', form: 'one');
      expect(await load('one'), isNull);
      expect(await load('two'), {'text': 'second'});
    });

    test('another account never sees them and drops them', () async {
      await save('one', 'mine');
      expect(await load('one', account: 'other'), isNull);
      expect(await load('one'), isNull);
    });

    test('a draft goes after 30 days, and the oldest past the limit', () async {
      await save('old', 'text');
      now = now.add(const Duration(days: 31));
      expect(await load('old'), isNull);
      for (var n = 0; n <= FormDraftStore.limit; n++) {
        now = now.add(const Duration(minutes: 1));
        await save('form-$n', '$n');
      }
      expect(await load('form-0'), isNull);
      expect(await load('form-1'), {'text': '1'});
    });
  });

  group('a form', () {
    late ProviderContainer container;

    setUp(() {
      final db = MemoryCommandJournalStorage();
      container = ProviderContainer.test(
        overrides: [
          firebaseAuthProvider.overrideWithValue(_Auth()),
          onDeviceStorageProvider.overrideWithValue(() async => db),
        ],
      );
    });

    Future<_FormState> open(WidgetTester tester, String name) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _Form(name, key: ValueKey(name)),
        ),
      );
      await pumpFeatureUi(tester);
      return tester.state(find.byType(_Form));
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const SizedBox.shrink(),
        ),
      );
      await pumpFeatureUi(tester);
    }

    testWidgets('brings back what was typed, even in its last moment', (
      tester,
    ) async {
      (await open(tester, 'message')).type('See you at');
      // Closed before the pause that would have kept it.
      await close(tester);
      expect((await open(tester, 'message')).text, 'See you at');
      await close(tester);
      expect((await open(tester, 'another')).text, '');
      await close(tester);
    });

    testWidgets('a form emptied, or sent after it closed, keeps nothing', (
      tester,
    ) async {
      final form = await open(tester, 'message');
      form.type('Never mind');
      await tester.pump(CatchMotion.searchDebounce);
      form.type('');
      await close(tester);
      final again = await open(tester, 'message');
      expect(again.text, '');
      again.type('Sent');
      final sent = again.dropDraft;
      await tester.pump(CatchMotion.searchDebounce);
      await close(tester);
      await sent();
      expect((await open(tester, 'message')).text, '');
      await close(tester);
    });

    testWidgets('what is being typed is never replaced', (tester) async {
      await container
          .read(formDraftStoreProvider)
          .save(account: 'me', form: 'message', values: {'text': 'Old'});
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const _Form('message'),
        ),
      );
      final form = tester.state<_FormState>(find.byType(_Form))..type('New');
      await pumpFeatureUi(tester);
      expect(form.text, 'New');
      await close(tester);
      expect(
        await container.read(formDraftControllerProvider('message').future),
        {'text': 'New'},
      );
    });
  });
}
