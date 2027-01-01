import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_banner_status.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:material_ui/material_ui.dart';

/// The strips under a screen's top bar for what holds for the whole app:
/// offline, practice. Screen layouts place them once, from what
/// `CatchBannerStatusScope` publishes.
///
/// A message about something on the page is a `CatchNotice.inline`.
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
    final tokens = CatchTokens.of(context);
    final foreground = _readableAccent(tokens, status.color);
    final rowChildren = <Widget>[
      Icon(status.icon, size: CatchIconSize.md, color: status.color),
      const SizedBox(width: CatchSpacing.micro10),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              status.label,
              style: CatchTextStyles.kicker(context, color: foreground),
            ),
            const SizedBox(height: CatchSpacing.s1),
            Text(
              status.message,
              style: CatchTextStyles.supporting(context, color: foreground),
            ),
          ],
        ),
      ),
    ];
    final actionWidgets = <Widget>[
      for (final action in status.actions)
        if (action.icon != null)
          CatchIconAction.icon(
            icon: action.icon!,
            tooltip: action.label,
            onPressed: action.onPressed,
            accent: status.color,
            variant: CatchIconActionVariant.plain,
          )
        else
          CatchButton.text(
            label: action.label,
            onPressed: action.onPressed,
            foregroundColor: foreground,
            minimumSize: const Size.square(CatchLayout.iconButtonSize),
          ),
    ];
    return Semantics(
      key: ValueKey('status_strip.${status.id}'),
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _background(tokens.bg, status.color),
          border: Border(
            bottom: BorderSide(
              color: status.color.withValues(
                alpha: CatchOpacity.lightOverlayBorder,
              ),
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CatchSpacing.screenPx,
            vertical: CatchSpacing.s2,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stacked =
                  MediaQuery.textScalerOf(context).scale(1) >= 1.4 ||
                  constraints.maxWidth < CatchLayout.statusStripInlineMinWidth;
              final statusActions = Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: CatchSpacing.s1,
                children: actionWidgets,
              );
              final row = Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ...rowChildren,
                  if (!stacked && actionWidgets.isNotEmpty) ...[
                    const SizedBox(width: CatchSpacing.s2),
                    statusActions,
                  ],
                ],
              );
              return ConstrainedBox(
                constraints: const BoxConstraints(minHeight: CatchSpacing.s12),
                child: stacked
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          row,
                          if (actionWidgets.isNotEmpty) ...[
                            const SizedBox(height: CatchSpacing.s2),
                            statusActions,
                          ],
                        ],
                      )
                    : row,
              );
            },
          ),
        ),
      ),
    );
  }

  static Color _background(Color background, Color accent) => Color.alphaBlend(
    accent.withValues(alpha: CatchOpacity.tabBarPillFill),
    background,
  );

  // Header copy/actions retain 4.5:1 contrast against their actual tint.
  static Color _readableAccent(CatchTokens tokens, Color accent) {
    final background = _background(tokens.bg, accent);
    final backgroundLuminance = background.computeLuminance() + 0.05;
    for (var step = 0; step <= 10; step++) {
      final candidate = Color.alphaBlend(
        Color.lerp(accent, tokens.ink, step / 10)!,
        background,
      );
      final luminance = candidate.computeLuminance() + 0.05;
      final contrast = luminance > backgroundLuminance
          ? luminance / backgroundLuminance
          : backgroundLuminance / luminance;
      if (contrast >= 4.5) return candidate;
    }
    return tokens.ink;
  }
}
