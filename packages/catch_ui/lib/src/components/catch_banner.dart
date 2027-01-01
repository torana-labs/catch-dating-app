import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_banner_status.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_notice_tone.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:material_ui/material_ui.dart';

/// The strips under a screen's top bar for what holds for the whole app, such
/// as being offline. Screen layouts place them once, from what
/// `CatchBannerStatusScope` publishes.
///
/// A message about something on the page is a `CatchNotice.inline`. A strip
/// looks like one that runs from edge to edge.
class CatchBanner extends StatelessWidget {
  /// Full-width, intrinsically measured bands placed by screen layouts.
  const CatchBanner.statuses({super.key, required this.statuses})
    : _status = null;

  const CatchBanner._({required CatchBannerStatus this._status})
    : statuses = const [];

  final List<CatchBannerStatus> statuses;
  final CatchBannerStatus? _status;

  @override
  Widget build(BuildContext context) {
    final status = _status;
    if (status == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final status in statuses) CatchBanner._(status: status),
        ],
      );
    }
    final t = CatchTokens.of(context);
    final tone = CatchNoticeTone.warning.colors(
      t,
      on: CatchRootScope.groundOf(context),
    );
    final copy = Row(
      spacing: CatchSpacing.s3,
      children: [
        Icon(
          status.icon ?? CatchNoticeTone.warning.icon,
          size: CatchIconSize.control,
          color: tone.icon,
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: CatchLayout.noticeTitleMessageGap,
            children: [
              CatchText(status.label, variant: CatchTextVariant.labelButton),
              CatchText(status.message, variant: CatchTextVariant.bodySmall),
            ],
          ),
        ),
      ],
    );
    final actions = status.actions.isEmpty
        ? null
        : CatchRootScope(
            data: CatchRootScope.dataOn(context, tone.ground),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: CatchSpacing.s2,
              children: [
                for (final action in status.actions)
                  CatchButton.row(
                    key: action.key,
                    label: action.label,
                    onPressed: action.onPressed,
                    status: action.status,
                  ),
              ],
            ),
          );
    return Semantics(
      key: ValueKey('status_strip.${status.id}'),
      container: true,
      liveRegion: true,
      child: ColoredBox(
        color: tone.fill,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: t.ink),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CatchSpacing.screenPx,
              vertical: CatchSpacing.s2,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked =
                    MediaQuery.textScalerOf(context).scale(1) >= 1.4 ||
                    constraints.maxWidth <
                        CatchLayout.statusStripInlineMinWidth;
                return ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: CatchSpacing.s12,
                  ),
                  child: actions == null
                      ? copy
                      : stacked
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: CatchSpacing.s2,
                          children: [copy, actions],
                        )
                      : Row(
                          spacing: CatchSpacing.s2,
                          children: [
                            Expanded(child: copy),
                            actions,
                          ],
                        ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
