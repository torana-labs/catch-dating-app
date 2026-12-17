import 'package:catch_dating_app/pages/frame/brand_handoff_overlay.dart';
import 'package:catch_dating_app/pages/frame/consumer_boot_screen.dart';
import 'package:catch_dating_app/pages/frame/consumer_bootstrap_screen.dart';
import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_platform/startup/startup_reel_memory.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/contract_preview.dart';
import '../../support/phone_preview.dart';

@widgetbook.UseCase(
  name: 'Consumer cold-start states',
  type: ConsumerBootScreen,
  path: '[P1 product surfaces]/Onboarding/Pages',
)
Widget consumerColdStartStates(BuildContext context) {
  return WidgetbookWrapCatalogFrame(
    title: 'ConsumerBootScreen',
    children: [
      WidgetbookPhoneStateCard(
        label: 'first launch: the reel',
        child: WidgetbookMaterialPhoneFrame(
          child: ConsumerBootScreen(
            handoff: StartupBrandHandoff(),
            reelMemory: InMemoryStartupReelMemory(),
            onFirstFlutterFrameReady: widgetbookNoop,
            onAnimationComplete: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookPhoneStateCard(
        label: 'later launches / reduced motion',
        child: WidgetbookMaterialPhoneFrame(
          child: ConsumerBootScreen(
            handoff: StartupBrandHandoff(),
            reelMemory: InMemoryStartupReelMemory(played: true),
            onFirstFlutterFrameReady: widgetbookNoop,
            onAnimationComplete: widgetbookNoop,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Consumer bootstrap lifecycle',
  type: ConsumerBootstrapScreen,
  path: '[P1 product surfaces]/Onboarding/Pages',
)
Widget consumerBootstrapLifecycle(BuildContext context) {
  return consumerColdStartStates(context);
}

@widgetbook.UseCase(
  name: 'Wordmark handover states',
  type: BrandHandoffOverlay,
  path: '[P1 product surfaces]/Onboarding/Pages',
)
Widget brandHandoffOverlayStates(BuildContext context) {
  Widget header(StartupBrandHandoff handoff) => WidgetbookMaterialPhoneFrame(
    child: StartupAnimationScope(
      handoff: handoff,
      child: BrandHandoffOverlay(
        handoff: handoff,
        child: Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.all(CatchSpacing.s5),
            child: StartupBrandTarget(
              color: CatchTokens.of(context).ink,
              child: const CatchWordmark(label: 'Lantern'),
            ),
          ),
        ),
      ),
    ),
  );
  return WidgetbookWrapCatalogFrame(
    title: 'BrandHandoffOverlay',
    children: [
      WidgetbookPhoneStateCard(
        label: 'from the reel: folds into the header',
        child: header(StartupBrandHandoff()..begin(CatchBrandReelMode.joined)),
      ),
      WidgetbookPhoneStateCard(
        label: 'from the launch screen',
        child: header(StartupBrandHandoff()..begin(CatchBrandReelMode.stacked)),
      ),
      WidgetbookPhoneStateCard(
        label: 'no handover',
        child: header(StartupBrandHandoff()),
      ),
    ],
  );
}
