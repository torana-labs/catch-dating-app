import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_definition.dart';
import 'package:catch_host_app/people/people_body.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/people_filter_sheet.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/saved_group_body.dart';
import 'package:catch_host_app/people/widgets/people_text_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart';
import 'people_test_pump.dart';

const _reliable = HostAudienceSegment.reliableAttendee;

Finder _key(String key) => find.byKey(ValueKey<String>(key));

class _Groups extends Fake implements HostSavedAudienceRepository {
  final names = <String>[];
  final requestIds = <String>{};
  HostSavedAudienceDefinition? saved;
  var failures = 0;

  @override
  Future<HostSavedAudience> upsertSavedAudience({
    required String organizerId,
    required String requestId,
    required String name,
    required HostSavedAudienceDefinition definition,
    String? audienceId,
    int? expectedRevision,
  }) async {
    names.add(name);
    requestIds.add(requestId);
    if (failures > 0) {
      failures--;
      throw StateError('offline');
    }
    saved = definition;
    return savedGroupAudience;
  }
}

HostPeopleBody _list(HostPeopleState state) => HostPeopleBody(
  state: state,
  onSearch: (_) {},
  onFilters: () {},
  onOpenPerson: (_) {},
  onLoadMore: () {},
  onRetry: () {},
  onClearFilters: () {},
  onShareForm: () {},
  onCreateEvent: () {},
);

void main() {
  test('requests with the same filters are the same request', () {
    HostPeopleRequest request(Set<String> tagIds, {bool reliable = false}) =>
        HostPeopleRequest(
          organizerId: 'org',
          tagIds: tagIds,
          more: {if (reliable) _reliable},
        );
    expect(request({'a', 'b'}), request({'b', 'a'}));
    expect(request({'a', 'b'}).hashCode, request({'b', 'a'}).hashCode);
    expect(request({'a'}), isNot(request({'a', 'b'})));
    expect(request({'a'}), isNot(request({'a'}, reliable: true)));
  });

  test('only filters somebody is in are offered, and those that are on', () {
    const state = HostPeopleState(
      status: HostPeopleStatus.ready,
      moreCounts: {
        HostAudienceSegment.needsConfirmation: 3,
        HostAudienceSegment.activeMember: 0,
      },
      more: {HostAudienceSegment.advocate},
    );
    expect(state.offered, {
      HostAudienceFilterGroup.reliability: [
        HostAudienceSegment.needsConfirmation,
      ],
      HostAudienceFilterGroup.referrals: [HostAudienceSegment.advocate],
    });
    expect(state.filtersOn, 1);
    expect(peopleFilteredState().filtersOn, 4);
  });

  testWidgets('the list names every filter in use', (tester) async {
    await pumpPeopleBody(tester, _list(peopleFilteredState()));
    expect(
      find.text(
        '1 person, most recent first · '
        'Regulars · Core crew or Brings snacks · Reliable',
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<CatchSearchField>(_key('host-people-search')).filterCount,
      4,
    );
  });

  testWidgets('a count that is only a floor is never one person', (
    tester,
  ) async {
    await pumpPeopleBody(tester, _list(peopleFilteredState(canLoadMore: true)));
    expect(find.textContaining('1+ people, most recent first'), findsOneWidget);

    await pumpPeopleBody(
      tester,
      _list(peopleFilteredState(people: const [], canLoadMore: true)),
    );
    expect(find.textContaining('1 person'), findsNothing);
  });

  testWidgets('an empty list says whether everyone was looked at', (
    tester,
  ) async {
    await pumpPeopleBody(tester, _list(peopleFilteredState(people: const [])));
    expect(find.text('Nobody matches these filters'), findsOneWidget);

    await pumpPeopleBody(
      tester,
      _list(peopleFilteredState(people: const [], canLoadMore: true)),
    );
    expect(find.text('Still looking'), findsOneWidget);
    expect(find.text('Keep looking'), findsOneWidget);
    expect(find.text('Nobody matches these filters'), findsNothing);

    await pumpPeopleBody(
      tester,
      _list(
        peopleFilteredState(
          people: const [],
          canLoadMore: true,
          loadingMore: true,
        ),
      ),
    );
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.textContaining('Nobody'), findsNothing);
  });

  testWidgets('the sheet turns tags and filters on and off', (tester) async {
    final tags = <String>[];
    final more = <HostAudienceSegment>[];
    var resets = 0;
    await pumpPeopleBody(
      tester,
      HostPeopleFilterSheet(
        state: peopleFilteredState(),
        onFilter: (_) {},
        onMore: more.add,
        onTag: tags.add,
        onReset: () => resets++,
        onSaveAsGroup: () {},
        onOpenGroup: (_) {},
        onOpenRemoved: () {},
        onDone: () {},
      ),
      size: const Size(390, 1600),
    );
    expect(
      tester.widget<CatchChip>(_key('host-people-tag-crew')).selected,
      isTrue,
    );
    expect(
      tester.widget<CatchChip>(_key('host-people-tag-photos')).selected,
      isFalse,
    );
    await tester.tap(_key('host-people-tag-photos'));
    await tester.tap(_key('host-people-more-advocate'));
    await tester.tap(_key('host-people-filter-reset'));
    expect(tags, ['photos']);
    expect(more, [HostAudienceSegment.advocate]);
    expect(resets, 1);
    // Nobody's membership ended, so nothing offers it.
    expect(_key('host-people-more-lapsedMember'), findsNothing);
  });

  testWidgets('with nothing on there is nothing to reset or save', (
    tester,
  ) async {
    await pumpPeopleBody(
      tester,
      hostPeopleFilterSheetWith(peopleState()),
      size: const Size(390, 1600),
    );
    expect(_key('host-people-filter-reset'), findsNothing);
    expect(_key('host-people-save-group'), findsNothing);
    expect(find.text('Your tags'), findsNothing);
  });

  group('on the People screen', () {
    Future<_Groups> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final groups = _Groups();
      final router = GoRouter(
        initialLocation: Routes.hostAudienceScreen.path,
        routes: [
          GoRoute(
            path: Routes.hostAudienceScreen.path,
            name: Routes.hostAudienceScreen.name,
            builder: (context, state) => const HostPeopleScreen(),
          ),
          GoRoute(
            path: Routes.hostSavedAudienceDetailScreen.path,
            name: Routes.hostSavedAudienceDetailScreen.name,
            builder: (context, state) =>
                Text('GROUP PAGE ${state.pathParameters['audienceId']}'),
          ),
        ],
      );
      addTearDown(router.dispose);
      HostPeopleState withTags({
        Set<String> tagIds = const {},
        Set<HostAudienceSegment> more = const {},
      }) => HostPeopleState(
        status: HostPeopleStatus.ready,
        filters: peopleState().filters,
        tags: peopleFilteredState().tags,
        moreCounts: peopleFilteredState().moreCounts,
        tagIds: tagIds,
        more: more,
        people: peopleContacts,
        matchCount: 3,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...hostPeopleCaptureOverrides(state: withTags()),
            hostSavedAudienceRepositoryProvider.overrideWithValue(groups),
            hostPeopleControllerProvider(
              HostPeopleRequest(
                organizerId: peopleOrganizer.id,
                tagIds: const {'crew'},
              ),
            ).overrideWithValue(withTags(tagIds: {'crew'})),
            hostPeopleControllerProvider(
              HostPeopleRequest(
                organizerId: peopleOrganizer.id,
                tagIds: const {'crew'},
                more: const {_reliable},
              ),
            ).overrideWithValue(withTags(tagIds: {'crew'}, more: {_reliable})),
          ],
          child: MaterialApp.router(
            theme: CatchTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Filter'));
      await pumpFeatureUi(tester);
      await tester.tap(_key('host-people-tag-crew'));
      await pumpFeatureUi(tester);
      await tester.tap(_key('host-people-more-reliableAttendee'));
      await pumpFeatureUi(tester);
      return groups;
    }

    testWidgets('reset takes every filter off', (tester) async {
      await pump(tester);
      expect(find.bySemanticsLabel('Filter, 2 on'), findsOneWidget);
      await tester.tap(_key('host-people-filter-reset'));
      await pumpFeatureUi(tester);
      expect(find.bySemanticsLabel('Filter, 2 on'), findsNothing);
      expect(_key('host-people-filter-reset'), findsNothing);
    });

    testWidgets('the filters save as a group, which opens; a failed save '
        'keeps the name and saves once', (tester) async {
      final groups = await pump(tester)
        ..failures = 1;
      await tester.tap(_key('host-people-save-group'));
      await pumpFeatureUi(tester);
      await tester.enterText(
        find.descendant(
          of: find.byType(HostPeopleTextSheet),
          matching: find.byType(EditableText),
        ),
        'Crew',
      );
      await tester.pump();
      await tester.tap(find.text('Save group'));
      await pumpFeatureUi(tester);
      expect(find.text('Save as a group'), findsOneWidget);
      expect(find.text('Crew'), findsOneWidget);

      await tester.tap(find.text('Save group'));
      await pumpFeatureUi(tester);
      expect(groups.names, ['Crew', 'Crew']);
      expect(groups.requestIds, hasLength(1));
      final rule =
          groups.saved!.predicates.single as HostSavedAudienceDirectoryFilters;
      expect(rule.segments, {_reliable});
      expect(rule.manualTagIds, {'crew'});
      expect(
        find.text('GROUP PAGE ${savedGroupAudience.audienceId}'),
        findsOneWidget,
      );
    });
  });

  testWidgets('a group made from filters says which', (tester) async {
    await pumpPeopleBody(
      tester,
      HostSavedGroupBody(
        state: filterGroupState,
        atLeast: 0,
        onAtLeast: (_) {},
        onOpenPerson: (_) {},
        onRetry: () {},
        onAddPeople: () {},
        rulesFocus: FocusNode(),
      ),
    );
    expect(find.text('Core crew or Removed tag'), findsOneWidget);
    expect(find.text('Regulars'), findsOneWidget);
    expect(find.text('Reliable'), findsOneWidget);
    expect(find.textContaining('more rule'), findsNothing);
  });
}
