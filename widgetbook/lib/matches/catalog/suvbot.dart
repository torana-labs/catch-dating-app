import 'package:catch_messaging/domain/suvbot_action_item.dart';
import 'package:catch_pages/chat/widgets/suvbot_dock.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_test_support/design_fixtures/matches_chat_surface_fixtures.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import '../../support/page_preview.dart';
import 'preview.dart';
import 'scope.dart';

@widgetbook.UseCase(
  name: 'Primitive states',
  type: SuvbotDock,
  path: '[P1 product surfaces]/Matches and chat/Primitives',
)
Widget suvbotActionBarPrimitiveStates(BuildContext context) {
  return WidgetbookMatchesAppRoleBoundary(
    role: AppRole.consumer,
    child: WidgetbookPageCatalogFrame(
      title: 'SuvbotDock',
      contractId: 'primitive.messaging.suvbot_action_bar',
      children: [
        WidgetbookPageStateCard(
          label: 'loaded actions',
          child: _SuvbotDockPrimitiveFrame(
            actions: CatchAsyncState<List<SuvbotActionItem>>.data(
              MatchesChatSurfaceFixtures.suvbotActions,
            ),
          ),
        ),
        WidgetbookPageStateCard(
          label: 'pending action',
          child: _SuvbotDockPrimitiveFrame(
            actions: CatchAsyncState<List<SuvbotActionItem>>.data(
              MatchesChatSurfaceFixtures.suvbotActions,
            ),
            pending: true,
          ),
        ),
        const WidgetbookPageStateCard(
          label: 'loading',
          child: _SuvbotDockPrimitiveFrame(
            actions: CatchAsyncState<List<SuvbotActionItem>>.loading(),
          ),
        ),
        WidgetbookPageStateCard(
          label: 'load error',
          child: _SuvbotDockPrimitiveFrame(
            actions: CatchAsyncState<List<SuvbotActionItem>>.error(
              StateError('Suvbot controls unavailable'),
              StackTrace.empty,
            ),
          ),
        ),
      ],
    ),
  );
}

@widgetbook.UseCase(
  name: 'Primitive states',
  type: SuvbotActionsSheet,
  path: '[P1 product surfaces]/Matches and chat/Primitives',
)
Widget suvbotActionsSheetStates(BuildContext context) {
  return WidgetbookMatchesAppRoleBoundary(
    role: AppRole.consumer,
    child: WidgetbookPageCatalogFrame(
      title: 'SuvbotActionsSheet',
      contractId: 'primitive.messaging.suvbot_actions_sheet',
      children: [
        WidgetbookPageStateCard(
          label: 'every control',
          child: WidgetbookMatchesDeviceFrame(
            height: WidgetbookPreviewLayout.matchesTallPreviewHeight,
            child: SuvbotActionsSheet(
              actions: MatchesChatSurfaceFixtures.suvbotActions,
            ),
          ),
        ),
      ],
    ),
  );
}

class _SuvbotDockPrimitiveFrame extends StatelessWidget {
  const _SuvbotDockPrimitiveFrame({
    required this.actions,
    this.pending = false,
  });

  final CatchAsyncState<List<SuvbotActionItem>> actions;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    return WidgetbookMatchesDeviceFrame(
      height: WidgetbookPreviewLayout.matchesTallPreviewHeight,
      child: Builder(
        builder: (context) {
          final t = CatchTokens.of(context);
          return Scaffold(
            backgroundColor: t.bg,
            body: SafeArea(
              child: Column(
                children: [
                  const Spacer(),
                  SuvbotDock(
                    actions: actions,
                    pending: pending,
                    onAction: (_) async {},
                    onTextAction: (_, _) async {},
                    onRetry: () {},
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
