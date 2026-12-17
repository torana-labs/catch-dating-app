import 'package:catch_dating_app/pages/chat/widgets/chat_share_card.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/riverpod_ui/catch_external_share_sheet.dart';
import 'package:catch_test_support/design_fixtures/matches_chat_surface_fixtures.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import '../../support/page_preview.dart';
import 'fixtures.dart';
import 'preview.dart';
import 'scope.dart';

@widgetbook.UseCase(
  name: 'Sheet states',
  type: CatchExternalShareSheet,
  path: '[P1 product surfaces]/Matches and chat/Components',
)
Widget chatShareCardSheetStates(BuildContext context) {
  return WidgetbookMatchesAppRoleBoundary(
    role: AppRole.consumer,
    child: WidgetbookPageCatalogFrame(
      title: 'CatchShareCardSheet',
      contractId: 'sheet.messaging.chat_share_card',
      children: [
        WidgetbookPageStateCard(
          label: 'export preview',
          child: WidgetbookMatchesDeviceFrame(
            height: WidgetbookPreviewLayout.celebrationViewportHeight,
            child: WidgetbookMatchesShareCardPreview(
              messages: MatchesChatSurfaceFixtures.conversationMessages,
              event: widgetbookMatchesEvent,
            ),
          ),
        ),
      ],
    ),
  );
}

@widgetbook.UseCase(
  name: 'Card states',
  type: ChatShareCard,
  path: '[P1 product surfaces]/Matches and chat/Components',
)
Widget chatShareCardStates(BuildContext context) {
  return WidgetbookMatchesAppRoleBoundary(
    role: AppRole.consumer,
    child: WidgetbookPageCatalogFrame(
      title: 'ChatShareCard',
      contractId: 'component.messaging.chat_share_card',
      children: [
        WidgetbookPageStateCard(
          label: 'event conversation card',
          child: WidgetbookMatchesPrimitiveReviewFrame(
            height: WidgetbookPreviewLayout.catchesSkeletonPreviewHeight,
            child: Padding(
              padding: CatchInsets.content,
              child: ChatShareCard(
                messages: MatchesChatSurfaceFixtures.conversationMessages,
                currentUid: MatchesChatSurfaceFixtures.viewerUid,
                event: widgetbookMatchesEvent,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
