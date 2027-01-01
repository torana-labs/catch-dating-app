// catch_ui: internal
import 'dart:ui' show ImageFilter;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/patterns/catch_screen_title_scope.dart';
import 'package:flutter/widgets.dart';

/// The one shape of a top bar's controls: a bordered, see-through capsule
/// around back, the actions or a pushed phone page's title. A single icon makes
/// it a circle.
///
/// With a [collapse] it is the title's: the capsule shows as the large title
/// settles into it, or as the page's own heading goes under the bar. Its
/// [child] never moves. With high contrast it is solid.
class CatchTopBarCapsuleSurface extends StatelessWidget {
  const CatchTopBarCapsuleSurface({
    super.key,
    this.collapse,
    required this.child,
  });

  final CatchScreenCollapse? collapse;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final collapse = this.collapse;
    final tokens = CatchTokens.of(context);
    final solid = MediaQuery.highContrastOf(context);
    final radius = BorderRadius.circular(CatchTopBarTokens.controlRadius);
    return Stack(
      children: [
        Positioned.fill(
          child: ListenableBuilder(
            listenable: collapse ?? kAlwaysCompleteAnimation,
            builder: (context, _) {
              final shown = collapse?.capsule ?? 1.0;
              if (shown == 0) return const SizedBox.expand();
              final sigma = CatchTopBarTokens.glassBlurSigma * shown;
              final fill = DecoratedBox(
                decoration: BoxDecoration(
                  color: tokens.raised.withValues(
                    alpha: (solid ? 1 : CatchTopBarTokens.glassFill) * shown,
                  ),
                  border: Border.all(
                    color: tokens.line.withValues(alpha: tokens.line.a * shown),
                  ),
                  borderRadius: radius,
                ),
                child: const SizedBox.expand(),
              );
              return DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  // Only outside the capsule, or it would darken what shows
                  // through.
                  boxShadow: CatchElevation.glass(shown: shown),
                ),
                child: solid
                    ? fill
                    : ClipRRect(
                        borderRadius: radius,
                        child: BackdropFilter(
                          filter: ImageFilter.blur(
                            sigmaX: sigma,
                            sigmaY: sigma,
                          ),
                          child: fill,
                        ),
                      ),
              );
            },
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: CatchTopBarTokens.controlExtent,
            minHeight: CatchTopBarTokens.controlExtent,
          ),
          child: Center(widthFactor: 1, heightFactor: 1, child: child),
        ),
      ],
    );
  }
}
