import 'package:catch_host_app/organizer/edit/host_organizer_edit_controller.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/page_edit_body.dart';
import 'package:catch_host_app/organizer/page_edit_preview.dart';
import 'package:catch_host_app/organizer/page_edit_screen.dart';
import 'package:catch_host_app/organizer/page_edit_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/widgets/organizer_identity_section.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_platform/theme/material_sdk_bridge.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

const _wide = Size(1440, 2600);
const _phone = Size(390, 1200);

OrganizerPage _typed(
  OrganizerPage page,
  Organizer organizer,
  PageEditDraft draft,
) => pageEditPreview(
  page,
  organizer: organizer,
  draft: draft,
  cityLabel: (id) => 'City $id',
  typeLabel: (type) => type.name,
);

/// The server's page, and how often it was asked for. Nothing else on it
/// answers, so a save or a publish from the preview fails the test.
class _Pages extends Fake implements OrganizerPageRepository {
  _Pages(this.answer);

  Future<OrganizerPage?> Function(int read) answer;
  int reads = 0;

  @override
  Future<OrganizerPage?> previewPage(String organizerId) => answer(++reads);
}

class _NoEdits extends Fake implements HostOrganizerEditActions {}

List<Override> _overrides(Organizer organizer, _Pages pages) => [
  hostOrganizerScopeProvider(organizerId: organizer.id).overrideWithValue((
    scope: HostOrganizerScope(
      uid: organizerOwnerUid,
      organizer: organizer,
      organizers: [organizer],
    ),
    gap: null,
    error: null,
  )),
  hostOrganizerEditControllerProvider.overrideWithValue(_NoEdits()),
  organizerPageRepositoryProvider.overrideWithValue(pages),
];

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _Pages pages, {
  Size size = _wide,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final organizer = lanternLane();
  final container = ProviderContainer(
    overrides: _overrides(organizer, pages),
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) =>
            OrganizerPageEditScreen(initialOrganizerId: organizer.id),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: MaterialSdkBridge.builder(),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return container;
}

Finder _onPage(String text) => find.descendant(
  of: find.byType(OrganizerPageEditPreview),
  matching: find.textContaining(text),
);

void main() {
  group('pageEditPreview', () {
    final organizer = lanternLane();
    final page = buildOrganizerPage(organizer, category: 'club');
    final draft = PageEditDraft.of(organizer);

    test('an untouched draft leaves the page as it is', () {
      final typed = _typed(page, organizer, draft);
      expect(typed.name, page.name);
      expect(typed.description, page.description);
      expect(typed.city, page.city);
      expect(typed.area, page.area);
      expect(typed.category, page.category);
      expect(typed.instagramHandle, page.instagramHandle);
    });

    test('typed words are on it, trimmed', () {
      final typed = _typed(
        page,
        organizer,
        draft.copyWith(
          name: ' Lantern Lane ',
          about: 'Quizzes. ',
          area: ' Khar ',
          instagram: '@Lantern.Lane',
          type: OrganizerType.venue,
        ),
      );
      expect(typed.name, 'Lantern Lane');
      expect(typed.description, 'Quizzes.');
      expect(typed.area, 'Khar');
      expect(typed.instagramHandle, 'lantern.lane');
      expect(typed.category, 'venue');
      expect(typed.upcomingEvents, same(page.upcomingEvents));
    });

    test('a cleared name keeps the saved one; an area that only repeats '
        'the new city goes', () {
      final typed = _typed(
        page,
        organizer,
        draft.copyWith(name: ' ', city: 'pune', area: 'City Pune'),
      );
      expect(typed.name, page.name);
      expect(typed.city, 'City pune');
      expect(typed.area, isNull);
    });

    test('words the listing brought stay: a save would not replace them', () {
      final listed = page.withWords(
        name: page.name,
        description: 'What the listing says.',
        city: page.city,
        area: page.area,
        category: 'Supper club',
        instagramHandle: page.instagramHandle,
      );
      final typed = _typed(
        listed,
        organizer,
        draft.copyWith(about: 'New words', type: OrganizerType.venue),
      );
      expect(typed.description, 'What the listing says.');
      expect(typed.category, 'Supper club');
    });

    test('a handle Instagram could not have, or on an unclaimed page, is '
        'not shown', () {
      expect(
        _typed(
          page,
          organizer,
          draft.copyWith(instagram: 'not a handle'),
        ).instagramHandle,
        isNull,
      );
      final unclaimed = buildOrganizerPage(
        lanternLane(instagramHandle: null),
        claim: OrganizerPageClaim.unclaimed,
      );
      expect(
        _typed(
          unclaimed,
          organizer,
          draft.copyWith(instagram: 'lantern'),
        ).instagramHandle,
        isNull,
      );
    });

    test('the phone and email are the typed ones', () {
      final typed = pageEditPreviewOrganizer(
        organizer,
        draft.copyWith(phone: ' 022 5550 0142 ', email: ' '),
      );
      expect(typed.phoneNumber, '022 5550 0142');
      expect(typed.email, isNull);
    });
  });

  testWidgets('a wide window shows the guest page beside the editor, with '
      'what is typed on it and nothing saved', (tester) async {
    final pages = _Pages((_) async => buildOrganizerPage(lanternLane()));
    await _pump(tester, pages);

    expect(find.text('What guests see'), findsOneWidget);
    expect(find.text('Private until you show your page'), findsOneWidget);
    // The page is in view, so the bar does not offer it again.
    expect(find.text('Preview'), findsNothing);
    expect(_onPage('Lantern Lane Social'), findsWidgets);

    await tester.enterText(
      find.byWidgetPredicate(
        (field) =>
            field is EditableText &&
            field.controller.text == 'Lantern Lane Social',
      ),
      'Lantern Night',
    );
    await pumpFeatureUi(tester);
    expect(_onPage('Lantern Night'), findsWidgets);
    expect(_onPage('Lantern Lane Social'), findsNothing);
    expect(pages.reads, 1);

    // Nothing on the page answers a press.
    expect(
      find.descendant(
        of: find.byType(OrganizerPageEditPreview),
        matching: _onPage('Lantern Night').hitTestable(),
      ),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey<String>('page-edit-listed')));
    await pumpFeatureUi(tester);
    expect(find.text('With changes you haven’t saved'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in const [1300.0, 1440.0]) {
    testWidgets('at $width the title, the note and the page share one edge', (
      tester,
    ) async {
      await _pump(
        tester,
        _Pages((_) async => buildOrganizerPage(lanternLane())),
        size: Size(width, 2600),
      );
      final context = tester.element(find.byType(OrganizerPageEditPreview));
      final edge = tester
          .getTopLeft(_onPage(context.l10n.hostOrganizerPagePreviewTitle))
          .dx;
      expect(tester.getTopLeft(find.byType(OrganizerHeroImage)).dx, edge);
      expect(
        tester
            .getTopLeft(_onPage(context.l10n.hostOrganizerPagePreviewPrivate))
            .dx,
        edge,
      );
    });
  }

  testWidgets('a saved photo or detail reads the page again', (tester) async {
    final pages = _Pages((_) async => buildOrganizerPage(lanternLane()));
    final container = await _pump(tester, pages);
    expect(pages.reads, 1);

    container.updateOverrides(_overrides(lanternLane(followers: 1300), pages));
    await pumpFeatureUi(tester);
    expect(pages.reads, 2);
  });

  testWidgets('a phone opens the page from the bar and reads nothing', (
    tester,
  ) async {
    final pages = _Pages((_) async => buildOrganizerPage(lanternLane()));
    await _pump(tester, pages, size: _phone);

    expect(find.text('Preview'), findsOneWidget);
    expect(find.text('What guests see'), findsNothing);
    expect(pages.reads, 0);
  });

  testWidgets('a page that cannot be built says what is missing, and one '
      'that failed can be read again', (tester) async {
    await _pump(tester, _Pages((_) async => null));
    expect(find.text('Nothing to preview yet'), findsOneWidget);
    expect(find.text('Add your details and a city first.'), findsOneWidget);
    await tester.tap(find.text('Finish details'));
    await pumpFeatureUi(tester);
    // The first detail still missing on the left takes the cursor.
    expect(
      find.descendant(
        of: find.byType(OrganizerPageEditBody),
        matching: find.byWidgetPredicate(
          (field) => field is EditableText && field.focusNode.hasFocus,
        ),
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    final pages = _Pages(
      (read) async => read == 1
          ? throw StateError('no answer')
          : buildOrganizerPage(lanternLane()),
    );
    await _pump(tester, pages);
    expect(_onPage('Lantern Lane Social'), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(OrganizerPageEditPreview),
        matching: find.byType(CatchButton),
      ),
    );
    await pumpFeatureUi(tester);
    expect(_onPage('Lantern Lane Social'), findsWidgets);
    expect(pages.reads, 2);
  });
}
