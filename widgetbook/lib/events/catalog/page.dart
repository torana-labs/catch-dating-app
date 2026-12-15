import 'package:catch_dating_app/pages/event/event_detail_body.dart';
import 'package:catch_dating_app/pages/event/event_page_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'fixtures.dart';

const _path = '[Event Detail]/Page';

@widgetbook.UseCase(name: 'Full page', type: EventDetailBody, path: _path)
Widget eventDetailBodyFullPage(BuildContext context) => _EventPagePreview(
  state: eventPageStateFrom(
    event: widgetbookEvent,
    organizer: widgetbookEventsOrganizer,
    reviews: widgetbookEventsReviews,
    moreEvents: widgetbookEventsAgendaEvents(),
    l10n: context.l10n,
    now: widgetbookEventsNow,
    canWriteReview: true,
    yourPlace: const EventPageYourPlace(companion: true, invite: true),
  ),
);

@widgetbook.UseCase(name: 'Empty sections', type: EventDetailBody, path: _path)
Widget eventDetailBodyEmptySections(BuildContext context) => _EventPagePreview(
  state: eventPageStateFrom(
    event: widgetbookEventDetailFixture(),
    organizer: null,
    reviews: const [],
    moreEvents: const [],
    l10n: context.l10n,
    now: widgetbookEventsNow,
  ),
);

@widgetbook.UseCase(name: 'Loading', type: EventDetailLoadingBody, path: _path)
Widget eventDetailBodyLoading(BuildContext context) =>
    const CatchRoot(child: CatchScreen(body: EventDetailLoadingBody()));

class _EventPagePreview extends StatelessWidget {
  const _EventPagePreview({required this.state});

  final EventPageState state;

  @override
  Widget build(BuildContext context) => CatchRoot(
    child: CatchScreen(
      body: EventDetailBody(
        state: state,
        enableMapNetworkTiles: false,
        onOpenOrganizer: () {},
        onOpenMap: () {},
        onOpenEvent: (_) {},
        onOpenCompanion: () {},
        onInvite: (_) {},
        onWriteReview: () {},
        onMessageHost: () {},
      ),
    ),
  );
}
