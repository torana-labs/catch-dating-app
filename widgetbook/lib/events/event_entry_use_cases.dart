import 'package:catch_bookings/data/event_entry_repository.dart';
import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_pages/event/event_entry_section.dart';
import 'package:catch_pages/event/event_entry_surface.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../support/page_preview.dart';
import 'catalog/fixtures.dart';

const _path = '[Event Detail]/Pair or team';
const _mine = EventEntryMine(
  entryId: 'team-1',
  name: 'Juniper',
  openPlaces: 1,
  memberNames: ['Asha', 'Rowan'],
);

EventEntryView _view({
  EventEntryKind kind = EventEntryKind.team,
  bool holdsPlace = true,
  bool open = true,
  EventEntryMine? mine,
  int? invitedPlaces,
}) => EventEntryView(
  kind: kind,
  holdsPlace: holdsPlace,
  open: open,
  mine: mine,
  invited: invitedPlaces == null
      ? null
      : EventEntryInvite(
          entryId: _mine.entryId,
          name: _mine.name,
          openPlaces: invitedPlaces,
        ),
);

@widgetbook.UseCase(
  name: 'Pair and team states',
  type: EventEntrySection,
  path: _path,
)
Widget eventEntrySectionStates(BuildContext context) =>
    WidgetbookPageCatalogFrame(
      title: 'EventEntrySection',
      contractId: 'section.event.entry',
      children: [
        for (final (label, view, invited, failed) in [
          ('start a team', _view(), false, false),
          ('start a pair', _view(kind: EventEntryKind.pair), false, false),
          ('invited', _view(invitedPlaces: 2), true, false),
          (
            'invited, not booked yet',
            _view(holdsPlace: false, invitedPlaces: 2),
            true,
            false,
          ),
          ('invited, now full', _view(invitedPlaces: 0), true, false),
          ('in a team', _view(mine: _mine), false, false),
          ('teams closed', _view(open: false), false, false),
          ('loading an invite', null, true, false),
          ('invite could not load', null, true, true),
        ])
          WidgetbookPageStateCard(
            label: label,
            child: EventEntrySection(
              view: view,
              invited: invited,
              failed: failed,
              pending: false,
              onRetry: () {},
              onStart: () {},
              onJoin: (_) {},
              onLeave: () {},
              onShare: (_, _) {},
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'Name a new team',
  type: EventEntryNameSheet,
  path: _path,
)
Widget eventEntryNameSheet(BuildContext context) => const Scaffold(
  body: Align(
    alignment: Alignment.bottomCenter,
    child: EventEntryNameSheet(kind: EventEntryKind.team),
  ),
);

@widgetbook.UseCase(
  name: 'Start, join and leave a team',
  type: EventEntrySurface,
  path: _path,
)
Widget eventEntrySurface(BuildContext context) => ProviderScope(
  overrides: [
    eventEntryRepositoryProvider.overrideWithValue(const _PreviewEntries()),
  ],
  child: Scaffold(
    body: SingleChildScrollView(
      child: EventEntrySurface(
        event: widgetbookEvent,
        booked: true,
        invitedTo: _mine.entryId,
      ),
    ),
  ),
);

class _PreviewEntries implements EventEntryRepository {
  const _PreviewEntries();

  @override
  Future<EventEntryView> view(String eventId, {String? entryId}) async =>
      _view(invitedPlaces: 2);

  @override
  Future<EventEntryView> start(String eventId, {String? name}) async =>
      _view(mine: _mine);

  @override
  Future<EventEntryView> join(String eventId, String entryId) async =>
      _view(mine: _mine);

  @override
  Future<EventEntryView> leave(String eventId) async => _view();
}
