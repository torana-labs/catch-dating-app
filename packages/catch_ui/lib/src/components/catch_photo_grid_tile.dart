import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_badge.dart';
import 'package:catch_ui/src/components/catch_icon_action.dart';
import 'package:catch_ui/src/foundations/catch_icons.g.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_dashed_outline_painter.dart';
import 'package:catch_ui/src/primitives/catch_graded_image.dart';
import 'package:catch_ui/src/primitives/catch_icon_tile.dart';
import 'package:catch_ui/src/primitives/catch_image_fallback_surface.dart';
import 'package:catch_ui/src/primitives/catch_loading_indicator.dart';
import 'package:catch_ui/src/primitives/catch_network_image.dart';
import 'package:catch_ui/src/primitives/catch_surface.dart';
import 'package:material_ui/material_ui.dart';

/// One photo, or the place for one, in a profile's photo grid.
///
/// With a [photoUrl] it shows the graded photo, an edit mark in its corner, an
/// optional [badge] such as "Main" and an optional [caption] such as the
/// photo's prompt. Without one it is an empty slot with a dashed edge and a
/// plus, dimmed when [onPress] is null. While [loading] a filled slot dims
/// under a spinner, and an empty one shows stripes and [placeholderLabel]
/// ("Photo 01"). [onDelete] adds a close button in the top corner, named by
/// [deleteLabel]. [reorderTarget] draws the selection edge while another photo
/// is dragged over it. [label] names the whole slot to a screen reader and in
/// its tooltip; the slot is a button only while it can be pressed.
class CatchPhotoGridTile extends StatelessWidget {
  const CatchPhotoGridTile({
    super.key,
    required this.label,
    this.photoUrl,
    this.loading = false,
    this.onPress,
    this.placeholderLabel,
    this.badge,
    this.caption,
    this.onDelete,
    this.deleteLabel,
    this.deleteKey,
    this.reorderTarget = false,
  });

  final String label;
  final String? photoUrl;
  final bool loading;
  final VoidCallback? onPress;

  /// The stripes' label while an empty slot uploads.
  final String? placeholderLabel;
  final String? badge;
  final String? caption;
  final VoidCallback? onDelete;
  final String? deleteLabel;

  /// The close button's key, for tests that press it.
  final Key? deleteKey;
  final bool reorderTarget;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    const radius = BorderRadius.all(Radius.circular(CatchRadius.lg));
    final photoUrl = this.photoUrl;
    final hasPhoto = photoUrl != null;
    final pending = loading && !hasPhoto;
    final badge = this.badge?.trim();
    final caption = this.caption?.trim();
    final onDelete = this.onDelete;
    final placeholderLabel = this.placeholderLabel;
    final press = loading ? null : onPress;

    final Widget content = hasPhoto
        ? CatchGradedImage(
            child: CatchNetworkImage(
              photoUrl,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (context, error, stackTrace) =>
                  CatchImageFallbackSurface(
                    backgroundColor: t.raised,
                    icon: CatchIcons.imageError,
                    iconColor: t.ink2,
                    iconSize: CatchIconSize.tile,
                  ),
            ),
          )
        : pending
        ? CustomPaint(
            painter: _StripePainter(
              background: t.raised,
              stripe: t.ink.withValues(
                alpha: CatchOpacity.photoScrimBarelyVisible,
              ),
            ),
            child: Center(
              child: ExcludeSemantics(
                child: Text(
                  placeholderLabel ?? '',
                  style: CatchTextStyles.monoLabelS(context, color: t.ink3),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          )
        : Center(
            child: Icon(
              CatchIcons.add,
              size: CatchIconSize.hero,
              color: onPress == null
                  ? t.ink3.withValues(alpha: CatchOpacity.disabledControl)
                  : t.ink3,
            ),
          );

    final edge = reorderTarget
        ? Border.all(color: t.primary, width: CatchStroke.selected)
        : hasPhoto || pending
        ? Border.all(color: t.line2, width: CatchStroke.hairline)
        : null;

    return Semantics(
      container: true,
      // The press surface below carries the name when the tile can be pressed.
      label: press == null ? label : null,
      enabled: press != null,
      image: hasPhoto,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: ClipRRect(
          borderRadius: radius,
          child: ColoredBox(
            color: t.raised,
            child: Stack(
              fit: StackFit.expand,
              children: [
                content,
                if (loading)
                  ColoredBox(
                    color: CatchTokens.editorialBlack.withValues(
                      alpha: CatchOpacity.photoUploadLoadingScrim,
                    ),
                    child: const Center(
                      child: CatchLoadingIndicator(
                        color: CatchTokens.editorialWhite,
                      ),
                    ),
                  ),
                if (hasPhoto && !loading && badge != null && badge.isNotEmpty)
                  Positioned(
                    top: CatchSpacing.s2,
                    left: CatchSpacing.s2,
                    child: ExcludeSemantics(
                      child: CatchBadge.functional(
                        label: badge,
                        backgroundColor: t.ink,
                        foregroundColor: t.bg,
                        borderColor: Colors.transparent,
                      ),
                    ),
                  ),
                if (hasPhoto && !loading)
                  Positioned(
                    bottom: CatchSpacing.micro6,
                    right: CatchSpacing.micro6,
                    child: CatchIconTile(
                      icon: CatchIcons.edit,
                      iconColor: t.ink,
                      backgroundColor: t.surface.withValues(
                        alpha: CatchOpacity.photoSlotEditChrome,
                      ),
                      borderColor: t.surface.withValues(
                        alpha: CatchOpacity.photoSlotEditChrome,
                      ),
                      size: CatchIconSize.row,
                      iconSize: CatchIconSize.sm,
                      radius: CatchRadius.pill,
                    ),
                  ),
                if (hasPhoto &&
                    !loading &&
                    caption != null &&
                    caption.isNotEmpty)
                  Positioned(
                    left: CatchSpacing.micro6,
                    right: CatchLayout.photoSlotDeleteControlInset,
                    bottom: CatchSpacing.micro6,
                    child: CatchBadge(
                      label: caption,
                      backgroundColor: CatchTokens.editorialBlack.withValues(
                        alpha: CatchOpacity.photoPromptScrim,
                      ),
                      foregroundColor: CatchTokens.editorialWhite,
                      borderColor: Colors.transparent,
                    ),
                  ),
                CatchSurface(
                  block: CatchSurfaceBlock.plain,
                  onPress: press,
                  semanticLabel: label,
                  child: const SizedBox.expand(),
                ),
                if (!loading && onDelete != null)
                  Positioned(
                    top: CatchSpacing.s1,
                    right: CatchSpacing.s1,
                    child: Tooltip(
                      message: deleteLabel ?? '',
                      child: CatchIconAction(
                        key: deleteKey,
                        variant: CatchIconActionVariant.plain,
                        size: CatchLayout.photoSlotDeleteExtent,
                        backgroundColor: t.surface.withValues(
                          alpha: CatchOpacity.photoSlotDeleteChrome,
                        ),
                        onPressed: onDelete,
                        child: Icon(
                          CatchIcons.close,
                          size: CatchIconSize.sm,
                          color: t.ink,
                        ),
                      ),
                    ),
                  ),
                IgnorePointer(
                  child: edge == null
                      ? CustomPaint(
                          foregroundPainter: CatchDashedOutlinePainter(
                            color: t.line2,
                            radius: radius,
                          ),
                        )
                      : DecoratedBox(
                          position: DecorationPosition.foreground,
                          decoration: BoxDecoration(
                            border: edge,
                            borderRadius: radius,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Diagonal stripes behind an empty slot that is uploading.
class _StripePainter extends CustomPainter {
  const _StripePainter({required this.background, required this.stripe});

  final Color background;
  final Color stripe;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final paint = Paint()
      ..color = stripe
      ..strokeWidth = CatchSpacing.s2;
    for (
      var start = -size.height;
      start < size.width;
      start += CatchSpacing.micro18
    ) {
      canvas.drawLine(
        Offset(start, size.height),
        Offset(start + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_StripePainter oldDelegate) =>
      oldDelegate.background != background || oldDelegate.stripe != stripe;
}
