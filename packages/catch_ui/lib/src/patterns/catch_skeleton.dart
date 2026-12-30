import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/patterns/catch_skeleton_block.dart';
import 'package:catch_ui/src/patterns/catch_skeleton_effect.dart';
import 'package:catch_ui/src/patterns/catch_skeleton_page_layout.dart';
import 'package:catch_ui/src/patterns/catch_skeleton_variant.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Derives loading paint from real content or a single unresolved leaf shape.
///
/// Loading is the page in outline, never a spinner: the same rows or cards in
/// gray, so nothing jumps when they arrive. Where a page has a layout of its
/// own, wrap that layout with sample data in [CatchSkeleton.content]. Where it
/// is one of the usual shapes, use [CatchSkeleton.page], which is drawn with
/// the same rows, tiles and fields the page will use. One part of a page is
/// `CatchSection.loading`.
class CatchSkeleton extends StatelessWidget {
  /// Representative text for measuring unresolved content, never product copy.
  ///
  /// Use only inside an enabled [CatchSkeleton.content] or a Section loading
  /// row. Skeletonizer paints its geometry; the loading owner excludes all
  /// sample semantics and interaction. Replace samples with real content before
  /// disabling loading. Const data keeps passive layout constructors const.
  static const sampleRecordTitle = 'Loading record';
  static const sampleMetadataText = 'Loading metadata';
  static const sampleDescriptionText = 'Loading description';
  static const samplePersonName = 'Loading person';
  static const sampleSupportingText = 'Loading supporting text';
  static const sampleContextText = 'Loading context';
  static const sampleTimestampText = 'Loading time';
  static const sampleLocationText = 'Loading location';
  static const sampleDateText = 'Loading date';

  const CatchSkeleton._({required this.child, this._box = false})
    : variant = CatchSkeletonVariant.shape,
      enabled = true,
      _shape = null;

  /// Derive placeholders from the real composition, restoring it when disabled.
  const CatchSkeleton.content({
    super.key,
    required this.child,
    this.enabled = true,
  }) : _box = false,
       variant = CatchSkeletonVariant.content,
       _shape = null;

  /// A whole page in outline, in one of the usual shapes.
  const CatchSkeleton.page(CatchSkeletonBlock shape, {super.key})
    : _box = false,
      child = const SizedBox.shrink(),
      variant = CatchSkeletonVariant.page,
      enabled = true,
      _shape = shape;

  /// Rounded-rectangle card placeholder.
  ///
  /// Defaults to full width with a 120 px height — a reasonable proxy for a
  /// `CatchSurface` card or another content shell.
  factory CatchSkeleton.card({
    double? width,
    double height = CatchLayout.skeletonCardHeight,
  }) {
    return CatchSkeleton._(
      box: true,
      child: Builder(
        builder: (context) => Container(
          width: width ?? double.infinity,
          height: height,
          decoration: BoxDecoration(
            color: CatchTokens.of(context).tile,
            borderRadius: BorderRadius.circular(CatchRadius.md),
          ),
        ),
      ),
    );
  }

  /// Fixed-size rounded rectangle placeholder.
  factory CatchSkeleton.box({
    double? width,
    required double height,
    double radius = CatchRadius.xs,
    BorderRadiusGeometry? borderRadius,
    Color? borderColor,
  }) {
    return CatchSkeleton._(
      child: Builder(
        builder: (context) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: CatchTokens.of(context).tile,
            borderRadius:
                borderRadius ?? BorderRadius.all(Radius.circular(radius)),
            border: borderColor == null ? null : Border.all(color: borderColor),
          ),
        ),
      ),
    );
  }

  /// Single text line placeholder.
  factory CatchSkeleton.text({double width = double.infinity}) {
    return CatchSkeleton._(
      child: Builder(
        builder: (context) => Container(
          width: width,
          height: CatchLayout.skeletonTextHeight,
          decoration: BoxDecoration(
            color: CatchTokens.of(context).tile,
            borderRadius: BorderRadius.circular(CatchRadius.xs),
          ),
        ),
      ),
    );
  }

  /// Multi-line text block placeholder.
  ///
  /// Renders [lines] rows with decreasing width (last line at 60%).
  factory CatchSkeleton.textBlock({int lines = 3}) {
    return CatchSkeleton._(
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < lines; i++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: i < lines - 1 ? CatchSpacing.s2 : CatchSpacing.s0,
                ),
                child: FractionallySizedBox(
                  widthFactor: i == lines - 1 ? 0.6 : 1.0,
                  child: Container(
                    height: CatchLayout.skeletonTextHeight,
                    decoration: BoxDecoration(
                      color: CatchTokens.of(context).tile,
                      borderRadius: BorderRadius.circular(CatchRadius.xs),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  final CatchSkeletonVariant variant;
  final Widget child;
  final bool enabled;
  final CatchSkeletonBlock? _shape;
  final bool _box;

  @override
  Widget build(BuildContext context) {
    if (_shape case final shape?) {
      final outline = CatchSkeletonPageLayout(shape: shape);
      return LayoutBuilder(
        builder: (context, constraints) => constraints.hasBoundedHeight
            // A page that does not scroll cuts its outline off at the bottom,
            // as it does the list that will be there.
            ? SingleChildScrollView(
                primary: false,
                physics: const NeverScrollableScrollPhysics(),
                child: outline,
              )
            : outline,
      );
    }
    return IgnorePointer(
      ignoring: enabled,
      child: ExcludeSemantics(
        excluding: enabled,
        child: variant == CatchSkeletonVariant.content
            ? Skeletonizer(
                enabled: enabled,
                effect: catchSkeletonEffect(context),
                // Every box is the page's gray: a card's own color belongs to
                // the event it will show, which is not known yet.
                containersColor: CatchTokens.of(context).tile,
                child: child,
              )
            : Skeletonizer.zone(
                effect: catchSkeletonEffect(context, box: _box),
                child: Skeleton.shade(child: child),
              ),
      ),
    );
  }
}
