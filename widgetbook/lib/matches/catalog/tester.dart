import 'package:catch_pages/chat/widgets/suvbot_dock.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import '../../support/page_preview.dart';
import 'preview.dart';
import 'scope.dart';

@widgetbook.UseCase(
  name: 'Sheet states',
  type: MatchTesterSheet,
  path: '[P1 product surfaces]/Matches and chat/Primitives',
)
Widget matchTesterSheetStates(BuildContext context) {
  return WidgetbookMatchesAppRoleBoundary(
    role: AppRole.consumer,
    child: WidgetbookPageCatalogFrame(
      title: 'MatchTesterSheet',
      contractId: 'sheet.messaging.match_tester',
      children: [
        WidgetbookPageStateCard(
          label: 'ready for phone input',
          child: const _MatchTesterSheetFrame(),
        ),
      ],
    ),
  );
}

class _MatchTesterSheetFrame extends StatelessWidget {
  const _MatchTesterSheetFrame();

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
              child: Align(
                alignment: Alignment.bottomCenter,
                child: const MatchTesterSheet(),
              ),
            ),
          );
        },
      ),
    );
  }
}
