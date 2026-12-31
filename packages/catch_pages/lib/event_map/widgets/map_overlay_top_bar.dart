import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The controls over the top of a full-bleed map: a round back button, the
/// screen's [title] beside it and one [trailing] control at the far end.
///
/// With a [title] the page's ground fades in behind the row, so the words read
/// on any map tile. Between the controls the map keeps every touch.
class MapOverlayTopBar extends StatelessWidget {
  const MapOverlayTopBar({
    super.key,
    this.title,
    this.trailing,
    this.below,
    this.backLabel,
    this.onBack,
  });

  /// One line, cut short before it reaches [trailing].
  final String? title;
  final Widget? trailing;
  final Widget? below;

  /// The back button's tooltip and screen-reader label; null uses the
  /// platform's.
  final String? backLabel;

  /// Null pops the nearest navigator.
  final VoidCallback? onBack;

  /// The scrim runs on below the row, by the bottom inset.
  static const EdgeInsets _rowInset = EdgeInsets.fromLTRB(
    CatchSpacing.s4,
    CatchSpacing.s4,
    CatchSpacing.s4,
    CatchSpacing.s6,
  );

  /// How far the bar reaches down from the top of the screen, for a map that
  /// frames its pins clear of it.
  static double coveredExtentOf(BuildContext context) =>
      MediaQuery.paddingOf(context).top +
      CatchSpacing.s4 +
      CatchIconAction.targetExtentFor(CatchIconAction.defaultSize);

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    final below = this.below;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Stack(
        children: [
          if (title != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coveredExtentOf(context) + CatchSpacing.s6,
              child: CatchMediaOverlay.mapChrome(
                base: CatchTokens.of(context).ground,
              ),
            ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: _rowInset,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    spacing: CatchSpacing.s3,
                    children: [
                      CatchIconAction(
                        variant: CatchIconActionVariant.float,
                        borderRadius: CatchRadius.pill,
                        tooltip:
                            backLabel ??
                            MaterialLocalizations.of(context).backButtonTooltip,
                        onPressed:
                            onBack ??
                            () => CatchWorkspaceBackScope.goBack(context),
                        child: CatchIcon(CatchIcons.back),
                      ),
                      Expanded(
                        child: title == null
                            ? const SizedBox.shrink()
                            : IgnorePointer(
                                child: Semantics(
                                  header: true,
                                  child: CatchText(
                                    title,
                                    variant: CatchTextVariant.titleBar,
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                      ),
                      ?trailing,
                    ],
                  ),
                  if (below != null) ...[
                    const SizedBox(height: CatchSpacing.s3),
                    below,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
