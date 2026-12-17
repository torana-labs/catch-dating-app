import 'package:catch_dating_app/pages/start/onboarding_welcome_body.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../preview_layout_contracts.dart';
import '../../support/contract_preview.dart';
import '../../support/phone_preview.dart';

Widget _scene(WelcomeReelFrame frame, {double landingValue = 0}) =>
    WidgetbookMaterialPhoneFrame(
      child: WelcomeSurface(
        onSkip: null,
        child: WelcomeSceneLayout(
          frame: frame,
          landingValue: landingValue,
          onContinue: widgetbookNoop,
          onExplore: widgetbookNoop,
        ),
      ),
    );

@widgetbook.UseCase(
  name: 'Welcome scene states',
  type: WelcomeSceneLayout,
  path: '[P1 product surfaces]/Onboarding/Pages',
)
Widget welcomeSceneStates(BuildContext context) {
  return WidgetbookWrapCatalogFrame(
    title: 'WelcomeSceneLayout',
    children: [
      WidgetbookPhoneStateCard(
        label: 'launch mark',
        child: _scene(WelcomeReelFrame.mark),
      ),
      WidgetbookPhoneStateCard(
        label: 'rolling',
        child: _scene(WelcomeReelTimeline.frameAtProgress(0.45)),
      ),
      WidgetbookPhoneStateCard(
        label: 'reduced-motion cross-fade',
        child: _scene(WelcomeReelFrame.crossfade(0.5)),
      ),
      WidgetbookPhoneStateCard(
        label: 'landed',
        child: _scene(WelcomeReelFrame.landed, landingValue: 1),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Reel viewport states',
  type: WelcomeReelViewport,
  path: '[P1 product surfaces]/Onboarding/Pages',
)
Widget welcomeReelViewportStates(BuildContext context) {
  Widget window(WelcomeReelFrame frame) => SizedBox(
    width: WidgetbookPreviewLayout.onboardingWelcomeLineWidth,
    height: CatchWelcomeTokens.welcomeReelRowHeight,
    child: WelcomeReelViewport(frame: frame),
  );

  return WidgetbookWrapCatalogFrame(
    title: 'WelcomeReelViewport',
    children: [
      WidgetbookPhoneStateCard(
        label: 'launch mark',
        child: window(WelcomeReelFrame.mark),
      ),
      WidgetbookPhoneStateCard(
        label: 'between rows',
        child: window(
          const WelcomeReelFrame(
            position: 2.5,
            leadOpacity: 1,
            cursorVisible: true,
          ),
        ),
      ),
      WidgetbookPhoneStateCard(
        label: 'landed',
        child: window(WelcomeReelFrame.landed),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Reel row states',
  type: WelcomeReelRow,
  path: '[P1 product surfaces]/Onboarding/Pages',
)
Widget welcomeReelRowStates(BuildContext context) {
  Widget row(int index) => SizedBox(
    width: WidgetbookPreviewLayout.onboardingWelcomeLineWidth,
    height: CatchWelcomeTokens.welcomeReelRowHeight,
    child: Stack(
      children: [
        WelcomeReelRow(
          index: index,
          offset: 0,
          opacity: 1,
          cursorVisible: true,
        ),
      ],
    ),
  );

  return WidgetbookWrapCatalogFrame(
    title: 'WelcomeReelRow',
    children: [
      WidgetbookPhoneStateCard(label: 'launch mark', child: row(0)),
      WidgetbookPhoneStateCard(label: 'activity verb', child: row(1)),
      WidgetbookPhoneStateCard(label: 'landed', child: row(welcomeLandingRow)),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Launch mark states',
  type: WelcomeLaunchImage,
  path: '[P1 product surfaces]/Onboarding/Pages',
)
Widget welcomeLaunchMarkStates(BuildContext context) {
  return const WidgetbookWrapCatalogFrame(
    title: 'WelcomeLaunchImage',
    children: [
      WidgetbookPhoneStateCard(
        label: 'cursor on',
        child: SizedBox.square(
          dimension: CatchWelcomeTokens.launchMarkExtent,
          child: WelcomeLaunchImage(),
        ),
      ),
      WidgetbookPhoneStateCard(
        label: 'cursor off',
        child: SizedBox.square(
          dimension: CatchWelcomeTokens.launchMarkExtent,
          child: WelcomeLaunchImage(cursorVisible: false),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Welcome surface',
  type: WelcomeSurface,
  path: '[P1 product surfaces]/Onboarding/Pages',
)
Widget welcomeCanvasStates(BuildContext context) {
  return const WidgetbookMaterialPhoneFrame(
    child: WelcomeSurface(
      onSkip: widgetbookNoop,
      child: Center(child: WelcomeLaunchImage()),
    ),
  );
}
