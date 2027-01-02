import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_notice_tone.dart';
import 'package:catch_ui/src/components/catch_banner_status.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// What holds for the whole app, such as being offline: a line of text on the
/// top bar's own ground, with no box. The bar draws it under its title or its
/// view switcher, from what `CatchBannerStatusScope` publishes; a screen with
/// no bar draws it at its top.
///
/// A message about something on the page is a `CatchNotice.inline`.
class CatchBanner extends StatelessWidget {
  const CatchBanner.statuses({super.key, required this.statuses});

  /// One line each.
  final List<CatchBannerStatus> statuses;

  /// How much of an action's tap target is clear above and below the words:
  /// part of the space around the line, wherever the bar puts it.
  static double targetSlackOf(BuildContext context) {
    final style = CatchTextVariant.bodySmall.style(
      CatchRootScope.sizeClassOf(context),
    );
    final line =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return math.max(
      0,
      (CatchPlatformTokens.minimumInteractiveExtent - line) / 2,
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (status, color) in [
        for (final status in statuses)
          (
            status,
            CatchNoticeTone.warning
                .colors(
                  CatchTokens.of(context),
                  on: CatchRootScope.groundOf(context),
                )
                .icon,
          ),
      ])
        Semantics(
          key: ValueKey('status_line.${status.id}'),
          container: true,
          liveRegion: true,
          // What does not fit after the rest goes under it.
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: CatchSpacing.s2,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: CatchSpacing.s2,
                children: [
                  Icon(
                    status.icon ?? CatchNoticeTone.warning.icon,
                    size: CatchIconSize.md,
                    color: color,
                  ),
                  Flexible(
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: color),
                      child: CatchText(
                        status.label,
                        variant: CatchTextVariant.bodySmall,
                      ),
                    ),
                  ),
                ],
              ),
              if (status.message case final message?)
                CatchText(
                  message,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
              if (status.action case final action?)
                CatchButton.text(
                  key: action.key,
                  label: action.label,
                  onPressed: action.onPressed,
                  status: action.status,
                  textStyle: CatchTextVariant.labelAction.style(
                    CatchRootScope.sizeClassOf(context),
                  ),
                  padding: EdgeInsets.zero,
                ),
            ],
          ),
        ),
    ],
  );
}
