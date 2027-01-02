import 'dart:async';

import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/page_notes_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_platform/theme/material_sdk_bridge.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

void main() {
  testWidgets('adds a note, and a retry sends the same request', (
    tester,
  ) async {
    final pages = _Pages()..refuse = _offline;
    final container = await _pump(tester, pages);
    await _openNote(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('page-note-text')),
        matching: find.byType(EditableText),
      ),
      '  We meet at the north gate.  ',
    );
    await tester.pump();
    await _tap(tester, 'page-note-save');
    expect(
      find.byKey(const ValueKey('page-note-save')),
      findsOneWidget,
      reason: 'a failure keeps what was typed',
    );

    pages.refuse = null;
    await _tap(tester, 'page-note-save');
    expect(pages.calls, hasLength(2));
    expect(pages.calls.first, pages.calls.last);
    expect(pages.calls.last.$1, 'add');
    expect(pages.calls.last.$3, 'We meet at the north gate.');
    expect(find.byKey(const ValueKey('page-note-save')), findsNothing);
    expect(
      container.read(catchNoticeControllerProvider).current?.title,
      'Your note is on your page',
    );
  });

  testWidgets("says why a note can't go on the page", (tester) async {
    final pages = _Pages()..refuse = _refused;
    await _pump(tester, pages);
    await _openNote(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('page-note-text')),
        matching: find.byType(EditableText),
      ),
      'Something unkind',
    );
    await tester.pump();
    await _tap(tester, 'page-note-save');
    expect(
      find.textContaining("This note can't go on the page."),
      findsOneWidget,
    );
  });

  testWidgets('a new note opens as a page, and Back leaves it', (tester) async {
    final pages = _Pages();
    await _pump(tester, pages);
    await _openNote(tester);
    final screen = find.byKey(const ValueKey('organizer-page-note-screen'));
    expect(screen, findsOneWidget);
    expect(
      ModalRoute.of(tester.element(screen)),
      isA<MaterialPageRoute<bool>>(),
    );
    await tester.binding.handlePopRoute();
    await pumpFeatureUi(tester);
    expect(screen, findsNothing);
    expect(pages.calls, isEmpty);
  });

  testWidgets('Back waits while a note is on its way', (tester) async {
    final sending = Completer<void>();
    final pages = _Pages()..wait = sending.future;
    await _pump(tester, pages);
    await _openNote(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('page-note-text')),
        matching: find.byType(EditableText),
      ),
      'We meet at the north gate.',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('page-note-save')));
    await tester.pump();
    final screen = find.byKey(const ValueKey('organizer-page-note-screen'));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(screen, findsOneWidget);
    sending.complete();
    await pumpFeatureUi(tester);
    expect(screen, findsNothing);
  });

  testWidgets('lists the pinned note first, then the newest', (tester) async {
    await _pump(
      tester,
      _Pages(),
      notes: [
        _note('old', 'Bring a light.', DateTime(2026, 10, 2)),
        _note('new', 'We meet at the north gate.', DateTime(2026, 11, 2)),
        _note('pin', 'Quiz starts at eight.', DateTime(2026, 9), pinned: true),
      ],
    );
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(
      top('Quiz starts at eight.'),
      lessThan(top('We meet at the north gate.')),
    );
    expect(top('We meet at the north gate.'), lessThan(top('Bring a light.')));
    expect(find.textContaining('Pinned · '), findsOneWidget);
  });

  testWidgets('five notes leave no room for another', (tester) async {
    await _pump(
      tester,
      _Pages(),
      notes: [
        for (var i = 0; i < 5; i += 1)
          _note('$i', 'Note $i', DateTime(2026, 10, i + 1)),
      ],
    );
    final add = tester.widget<CatchButton>(
      find.byKey(const ValueKey('page-notes-add')),
    );
    expect(add.onPressed, isNull);
  });

  testWidgets('a change that did not go through is said over its note', (
    tester,
  ) async {
    final pages = _Pages()..refuse = _offline;
    final container = await _pump(
      tester,
      pages,
      notes: [
        _note('new', 'We meet at the north gate.', DateTime(2026, 11, 2)),
        _note('old', 'Bring a light.', DateTime(2026, 10, 2)),
      ],
    );
    await _tap(tester, 'page-notes-old');
    await _tap(tester, 'page-notes-remove');
    final said = find.byType(CatchNotice);
    expect(said, findsOneWidget);
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    expect(
      top(said),
      greaterThan(top(find.text('We meet at the north gate.'))),
    );
    expect(top(said), lessThan(top(find.text('Bring a light.'))));
    expect(container.read(catchNoticeControllerProvider).current, isNull);

    pages.refuse = null;
    await _tap(tester, 'page-notes-old');
    await _tap(tester, 'page-notes-remove');
    expect(pages.calls, hasLength(2));
    expect(said, findsNothing);
  });

  testWidgets('keeps a note first, and removes one', (tester) async {
    final pages = _Pages();
    await _pump(tester, pages);
    await _tap(tester, 'page-notes-gate');
    await _tap(tester, 'page-notes-pin');
    expect(pages.calls.single.$1, 'pin');
    expect(pages.calls.single.$3, 'gate true');

    await _tap(tester, 'page-notes-gate');
    await _tap(tester, 'page-notes-remove');
    expect(pages.calls.last.$1, 'remove');
    expect(pages.calls.last.$3, 'gate');
  });

  testWidgets('a second note is pinned while the first still is', (
    tester,
  ) async {
    final saving = Completer<void>();
    final pages = _Pages()..wait = saving.future;
    await _pump(
      tester,
      pages,
      notes: [
        for (final id in ['gate', 'quiz'])
          _note(id, 'About the $id.', DateTime(2026, 11, 2)),
      ],
    );
    for (final id in ['gate', 'quiz']) {
      for (final key in ['page-notes-$id', 'page-notes-pin']) {
        await tester.tap(find.byKey(ValueKey<String>(key)));
        await tester.pump();
        await pumpFeatureUiFor(tester, const Duration(seconds: 1));
      }
    }
    expect(
      [for (final call in pages.calls) call.$3],
      ['gate true', 'quiz true'],
    );
    saving.complete();
    await pumpFeatureUi(tester);
  });
}

final _offline = _failure('unavailable', 'offline');
final _refused = _failure(
  'invalid-argument',
  "This note can't go on the page. Change the wording and try again.",
);

BackendOperationException _failure(String code, String message) =>
    BackendOperationException(
      code: code,
      message: message,
      cause: FirebaseFunctionsException(code: code, message: message),
      context: const BackendErrorContext(
        service: BackendService.functions,
        action: 'addNote',
      ),
    );

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await pumpFeatureUi(tester);
}

Future<void> _openNote(WidgetTester tester) => _tap(tester, 'page-notes-add');

OrganizerNote _note(
  String id,
  String text,
  DateTime createdAt, {
  bool pinned = false,
}) => OrganizerNote(id: id, text: text, pinned: pinned, createdAt: createdAt);

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _Pages pages, {
  List<OrganizerNote>? notes,
}) async {
  tester.view.physicalSize = const Size(390, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final organizer = lanternLane().copyWith(
    notes:
        notes ??
        [_note('gate', 'We meet at the north gate.', DateTime(2026, 11, 2))],
  );
  final container = ProviderContainer(
    overrides: [
      hostOrganizerScopeProvider(organizerId: organizer.id).overrideWithValue((
        scope: HostOrganizerScope(
          uid: organizerOwnerUid,
          organizer: organizer,
          organizers: [organizer],
        ),
        gap: null,
        error: null,
      )),
      organizerPageRepositoryProvider.overrideWithValue(pages),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: MaterialSdkBridge.builder(),
        home: OrganizerPageNotesScreen(initialOrganizerId: organizer.id),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return container;
}

/// Records what was asked: the command, its request id, and what it was for.
class _Pages extends Fake implements OrganizerPageRepository {
  final calls = <(String, String?, String)>[];
  Object? refuse;
  Future<void>? wait;

  Future<void> _answer() async {
    await wait;
    if (refuse case final error?) throw error;
  }

  @override
  Future<void> addNote({
    required String organizerId,
    required String requestId,
    required String text,
    required bool pinned,
  }) {
    calls.add(('add', requestId, text));
    return _answer();
  }

  @override
  Future<void> pinNote({
    required String organizerId,
    required String requestId,
    required String noteId,
    required bool pinned,
  }) {
    calls.add(('pin', requestId, '$noteId $pinned'));
    return _answer();
  }

  @override
  Future<void> removeNote({
    required String organizerId,
    required String requestId,
    required String noteId,
  }) {
    calls.add(('remove', requestId, noteId));
    return _answer();
  }
}
