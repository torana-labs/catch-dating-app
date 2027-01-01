import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/inbox/widgets/chat_conversations_list.dart';
import 'package:catch_pages/inbox/widgets/chats_empty_state.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import '../../support/page_preview.dart';
import 'fixtures.dart';
import 'preview.dart';
import 'scope.dart';

@widgetbook.UseCase(
  name: 'Sections',
  type: ChatConversationsList,
  path: '[P1 product surfaces]/Matches and chat/Components',
)
Widget chatConversationsListStates(BuildContext context) {
  final viewModel = widgetbookMatchesConsumerViewModel();
  return WidgetbookMatchesAppRoleBoundary(
    role: AppRole.consumer,
    child: WidgetbookPageCatalogFrame(
      title: 'ChatConversationsList',
      contractId: 'component.messaging.chat_conversations_list',
      children: [
        WidgetbookPageStateCard(
          label: 'people you met',
          child: WidgetbookMatchesPrimitiveReviewFrame(
            height: WidgetbookPreviewLayout.profileSectionPreviewHeight,
            child: ChatConversationsList(
              title: 'People you met',
              note: '${viewModel.visibleThreadCount}',
              matches: [...viewModel.newMatches, ...viewModel.conversations],
              selectedMatchId: viewModel.conversations.firstOrNull?.matchId,
              onThreadSelected: (_) {},
            ),
          ),
        ),
        WidgetbookPageStateCard(
          label: 'search found nobody',
          child: WidgetbookMatchesPrimitiveReviewFrame(
            height: WidgetbookPreviewLayout.profileSectionPreviewHeight,
            child: ChatConversationsList(
              title: 'People you met',
              matches: const [],
              empty: 'No chats match your search',
              onThreadSelected: (_) {},
            ),
          ),
        ),
      ],
    ),
  );
}

@widgetbook.UseCase(
  name: 'Empty states',
  type: CatchEmptyState,
  path: '[P1 product surfaces]/Matches and chat/Components',
)
Widget chatsEmptyStateVariants(BuildContext context) {
  return WidgetbookMatchesAppRoleBoundary(
    role: AppRole.consumer,
    child: WidgetbookPageCatalogFrame(
      title: 'Chats empty states',
      contractId: 'component.messaging.chats_empty_state',
      children: [
        WidgetbookPageStateCard(
          label: 'no conversations',
          child: WidgetbookMatchesPrimitiveReviewFrame(
            height: WidgetbookPreviewLayout.profileSectionPreviewHeight,
            child: Builder(builder: (context) => chatsEmptyState(context.l10n)),
          ),
        ),
        WidgetbookPageStateCard(
          label: 'search empty',
          child: WidgetbookMatchesPrimitiveReviewFrame(
            height: WidgetbookPreviewLayout.profileSectionPreviewHeight,
            child: Builder(
              builder: (context) => chatsNoSearchResultsState(context.l10n),
            ),
          ),
        ),
      ],
    ),
  );
}
