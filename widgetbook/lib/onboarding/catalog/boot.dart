import 'package:catch_dating_app/pages/frame/brand_handoff_overlay.dart';
import 'package:catch_dating_app/pages/frame/launch_boot_screen.dart';
import 'package:catch_dating_app/pages/frame/launch_bootstrap_screen.dart';
import 'package:catch_platform/startup/startup_animation_scope.dart';
import 'package:catch_platform/startup/startup_reel_memory.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/contract_preview.dart';
import '../../support/phone_preview.dart';

@widgetbook.UseCase(
  name: 'Cold-start states',
  type: LaunchBootScreen,
  path: '[P1 product surfaces]/Onboarding/Pages',
)
Widget coldStartStates(BuildContext context) {
  return WidgetbookWrapCatalogFrame(
    title: 'LaunchBootScreen',
    children: [
      WidgetbookPhoneStateCard(
        label: 'first launch: the reel',
        child: WidgetbookMaterialPhoneFrame(
          child: LaunchBootScreen(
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
          child: LaunchBootScreen(
            handoff: StartupBrandHandoff(),
            reelMemory: InMemoryStartupReelMemory(played: true),
            onFirstFlutterFrameReady: widgetbookNoop,
            onAnimationComplete: widgetbookNoop,
          ),
        ),
      ),
      WidgetbookPhoneStateCard(
        label: 'Host: the lockup, no reel',
        child: WidgetbookMaterialPhoneFrame(
          child: LaunchBootScreen(
            handoff: StartupBrandHandoff(variant: CatchBrandReelVariant.host),
            reelMemory: InMemoryStartupReelMemory(),
            onFirstFlutterFrameReady: widgetbookNoop,
            onAnimationComplete: widgetbookNoop,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Bootstrap lifecycle',
  type: LaunchBootstrapScreen,
  path: '[P1 product surfaces]/Onboarding/Pages',
)
Widget bootstrapLifecycle(BuildContext context) {
  return coldStartStates(context);
}

@widgetbook.UseCase(
  name: 'Wordmark handover states',
  type: BrandHandoffOverlay,
  path: '[P1 product surfaces]/Onboarding/Pages',
)
Widget brandHandoffOverlayStates(BuildContext context) {
  final tokens = CatchTokens.of(context);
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
              color: tokens.ink,
              hostColor: tokens.deepCoral,
              child: CatchWordmark(
                label: 'Lantern',
                subBrand: handoff.variant == CatchBrandReelVariant.host
                    ? 'host'
                    : null,
              ),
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
        label: 'Host: folds into the Host header',
        child: header(
          StartupBrandHandoff(variant: CatchBrandReelVariant.host)
            ..begin(CatchBrandReelMode.stacked),
        ),
      ),
      WidgetbookPhoneStateCard(
        label: 'no handover',
        child: header(StartupBrandHandoff()),
      ),
    ],
  );
}
