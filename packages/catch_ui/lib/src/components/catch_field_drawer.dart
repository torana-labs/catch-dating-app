import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:material_ui/material_ui.dart';

/// Full-row disclosure below a field header, including its supporting content.
///
/// Metadata, body and secondary actions retain their order and spacing before
/// the commit footer. Root validation remains outside this clipped drawer.
class CatchFieldDrawer extends StatelessWidget {
  const CatchFieldDrawer({
    super.key,
    required this.open,
    required this.offstage,
    this.body,
    this.meta,
    this.actions,
    required this.startPadding,
    required this.endPadding,
    required this.bottomPadding,
    required this.revealDuration,
    required this.opacityDuration,
    required this.onRevealEnd,
    this.footer,
    this.revealTargetKey,
  });

  final bool open;
  final bool offstage;
  final Widget? body;
  final Widget? meta;
  final Widget? actions;
  final Widget? footer;
  final double startPadding;
  final double endPadding;
  final double bottomPadding;
  final Duration revealDuration;
  final Duration opacityDuration;
  final VoidCallback onRevealEnd;
  final Key? revealTargetKey;

  @override
  Widget build(BuildContext context) {
    final scope = CatchRootScope.maybeOf(context);
    final animationsDisabled =
        MediaQuery.maybeOf(context)?.disableAnimations == true;
    final resolvedRevealDuration = animationsDisabled
        ? Duration.zero
        : revealDuration;
    final resolvedOpacityDuration = animationsDisabled
        ? Duration.zero
        : opacityDuration;
    final revealedContent = KeyedSubtree(
      key: revealTargetKey,
      child: GestureDetector(
        key: const ValueKey('catch-field-control-tap-barrier'),
        behavior: HitTestBehavior.opaque,
        // The barrier absorbs pointer taps; only its controls are actions.
        excludeFromSemantics: true,
        onTap: () {},
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: startPadding,
            end: endPadding,
            top: CatchFieldTokens.controlTopGap,
            bottom: bottomPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (meta != null)
                Align(alignment: Alignment.centerRight, child: meta),
              if (body != null) ...[
                if (meta != null) const SizedBox(height: CatchSpacing.s2),
                // Open, the field is a filled box: a section in it draws none
                // of its own, and buttons are filled as on any box.
                CatchBoxScope(
                  inBox: true,
                  child: scope == null
                      ? body!
                      : CatchRootScope(
                          data: scope.copyWith(
                            ground: switch (scope.ground) {
                              CatchGround.ground => CatchGround.tile,
                              CatchGround.night => CatchGround.nightTile,
                              final ground => ground,
                            },
                          ),
                          child: body!,
                        ),
                ),
              ],
              if (actions != null) ...[
                if (meta != null || body != null)
                  const SizedBox(height: CatchSpacing.s2),
                actions!,
              ],
              if (footer != null) ...[
                const SizedBox(height: CatchFieldTokens.actionBarTopGap),
                footer!,
              ],
            ],
          ),
        ),
      ),
    );

    return ExcludeSemantics(
      excluding: !open,
      child: ExcludeFocus(
        excluding: !open,
        child: IgnorePointer(
          ignoring: !open,
          child: TweenAnimationBuilder<double>(
            key: const ValueKey('catch-field-expansion'),
            duration: resolvedRevealDuration,
            curve: CatchMotion.standardCurve,
            tween: Tween<double>(end: open ? 1 : 0),
            onEnd: onRevealEnd,
            child: revealedContent,
            builder: (context, reveal, child) => Offstage(
              offstage: offstage || (!open && reveal == 0),
              child: ClipRect(
                clipper: const _CatchFieldDisclosureClipper(),
                child: AnimatedOpacity(
                  key: const ValueKey('catch-field-control-opacity'),
                  duration: resolvedOpacityDuration,
                  curve: CatchMotion.standardCurve,
                  opacity: open ? 1 : 0,
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: reveal,
                    child: Transform.translate(
                      key: const ValueKey('catch-field-control-slide'),
                      offset: Offset(0, CatchSpacing.s2 * (1 - reveal)),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CatchFieldDisclosureClipper extends CustomClipper<Rect> {
  const _CatchFieldDisclosureClipper();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    0,
    0,
    size.width,
    size.height +
        CatchFieldTokens.focusRingOffset +
        CatchFieldTokens.focusRingWidth,
  );

  @override
  bool shouldReclip(_CatchFieldDisclosureClipper oldClipper) => false;
}
