import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/contract_preview.dart';

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchBrandReel,
  path: '[Core primitives]/Typography',
)
Widget catchBrandReelContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchBrandReel',
    contractId: 'catch.text.brand_reel',
    states: const [
      'launch',
      'mid-reel',
      'joined',
      'fold',
      'host launch',
      'host fold',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'launch',
        description: 'The launch screen: out over more, centred on night ink.',
        child: _Phone(
          child: CatchBrandReel(
            frame: CatchBrandReelFrame.splash,
            scaleBlend: 0,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'mid-reel',
        description: 'A phrase lit on the seam while the strips drift.',
        child: _Phone(
          child: CatchBrandReel(frame: CatchBrandReelTimeline.frameAt(2500)),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'joined',
        description: 'The second line risen onto the first: the wordmark.',
        child: _Phone(
          child: CatchBrandReel(frame: CatchBrandReelFrame.settled.withJoin(1)),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'fold',
        description: 'Halfway into a header while the night ground clears.',
        child: _Phone(
          child: CatchBrandReel.handover(
            from: CatchBrandReelMode.joined,
            landing: CatchBrandLanding(
              origin: const Offset(24, 96),
              scale: 0.032,
              color: CatchTokens.light.ink,
            ),
            progress: 0.5,
            ground: 0.4,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'host launch',
        description:
            'The Host launch screen: the stack with host under it in coral, '
            'as the Host icon sets it.',
        child: _Phone(
          child: CatchBrandReel(
            frame: CatchBrandReelFrame.splash,
            scaleBlend: 0,
            variant: CatchBrandReelVariant.host,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'host fold',
        description:
            'Halfway from the Host stack into the Host header, host '
            'moving onto the line.',
        child: _Phone(
          child: CatchBrandReel.handover(
            from: CatchBrandReelMode.stacked,
            variant: CatchBrandReelVariant.host,
            landing: CatchBrandLanding(
              origin: const Offset(24, 96),
              scale: 0.032,
              color: CatchTokens.light.ink,
              hostColor: CatchTokens.light.deepCoral,
            ),
            progress: 0.5,
            ground: 0.4,
          ),
        ),
      ),
    ],
  );
}

class _Phone extends StatelessWidget {
  const _Phone({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: WidgetbookPreviewLayout.phoneChromeWidth,
    height: WidgetbookPreviewLayout.defaultPhonePreviewHeight,
    child: child,
  );
}
