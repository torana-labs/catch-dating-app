import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/components/catch_top_bar.dart';
import 'package:catch_ui/src/components/catch_top_bar_navigation.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// Handoff `StepHeader`: the `step` top bar (back, the step counter and the
/// segmented meter, then the title) with an optional context line under it.
class CatchStepHeader extends StatelessWidget {
  const CatchStepHeader({
    super.key,
    required this.title,
    required this.stepLabelBuilder,
    required this.compactStepLabelBuilder,
    this.subtitle,
    this.kicker,
    this.step,
    this.total,
    this.onBack,
    this.showBack = true,
    this.leadingType,
    this.onStepOverview,
    this.stepOverviewSemanticsLabel,
    this.trailing,
    this.gutter = true,
  });

  final String title;
  final String Function(int step, int total) stepLabelBuilder;
  final String Function(int step, int total) compactStepLabelBuilder;
  final String? subtitle;
  final String? kicker;
  final int? step;
  final int? total;
  final VoidCallback? onBack;
  final bool showBack;
  final CatchTopBarNavigationMode? leadingType;
  final VoidCallback? onStepOverview;
  final String? stepOverviewSemanticsLabel;
  final Widget? trailing;
  final bool gutter;

  @override
  Widget build(BuildContext context) {
    final hasProgress = step != null && total != null && total! > 0;
    final clampedStep = hasProgress ? step!.clamp(1, total!) : null;
    // Under very large text the counter takes its compact form.
    final stepLabel = hasProgress
        ? (MediaQuery.textScalerOf(context).scale(1) >= 1.6
              ? compactStepLabelBuilder
              : stepLabelBuilder)(clampedStep!, total!)
        : null;
    final mode =
        leadingType ??
        (showBack
            ? CatchTopBarNavigationMode.back
            : CatchTopBarNavigationMode.none);
    final contextLine = [?kicker, ?subtitle].join(' · ');
    final overview = onStepOverview;
    final trailing =
        this.trailing ??
        (hasProgress && overview != null
            ? CatchIconAction.icon(
                icon: CatchIcons.checklist,
                tooltip:
                    stepOverviewSemanticsLabel ??
                    stepLabelBuilder(clampedStep!, total!),
                onPressed: overview,
                variant: CatchIconActionVariant.bordered,
                size: GeneratedCatchSizeTokens.controlMd,
              )
            : null);
    final gutterWidth = switch (CatchRootScope.sizeClassOf(context)) {
      CatchWindowSize.compact => GeneratedCatchLayoutTokens.gutterCompact,
      CatchWindowSize.medium => GeneratedCatchLayoutTokens.gutterMedium,
      CatchWindowSize.expanded => GeneratedCatchLayoutTokens.gutterExpanded,
    };

    // The context line sits on the bar's own ground.
    return ColoredBox(
      color: CatchTokens.of(context).ground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          CatchTopBar(
            variant: CatchTopBarVariant.step,
            title: title,
            back: switch (mode) {
              CatchTopBarNavigationMode.none => null,
              CatchTopBarNavigationMode.close => CatchTopBarBack(
                onPressed: onBack,
                close: true,
              ),
              _ => CatchTopBarBack(onPressed: onBack),
            },
            step: hasProgress
                ? CatchTopBarStep(
                    index: clampedStep!,
                    total: total!,
                    label: stepLabel!,
                  )
                : null,
            actions: [?trailing],
          ),
          if (contextLine.isNotEmpty)
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: gutter ? gutterWidth : CatchSpacing.s0,
              ),
              child: CatchText(contextLine, tone: CatchTextTone.secondary),
            ),
        ],
      ),
    );
  }
}
