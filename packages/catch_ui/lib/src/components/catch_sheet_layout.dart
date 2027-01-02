// catch_ui: internal
import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_baseline_overhang_layout.dart';
import 'package:catch_ui/src/components/catch_notice.dart';
import 'package:catch_ui/src/components/catch_notice_tone.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:catch_ui/src/primitives/catch_sheet_drag_indicator.dart';
import 'package:catch_ui/src/primitives/catch_sheet_scope.dart';
import 'package:material_ui/material_ui.dart';

/// The frame of a sheet that stands on the bottom edge of the screen.
///
/// It is as tall as what it holds, up to 90% of the room above the keyboard.
/// Then its [child] scrolls, and fades out above the [footer], which stays in
/// view. Where that would leave too little to read, as on a phone held
/// sideways with the keyboard open, the footer scrolls with the rest.
class CatchSheetLayout extends StatelessWidget {
  const CatchSheetLayout({
    super.key,
    required this.child,
    this.header,
    this.error,
    this.footer,
    this.busy = false,
  });

  /// The title. It scrolls with the rest.
  final Widget? header;
  final Widget child;

  /// What went wrong, above the [footer]. A long one scrolls by itself, so it
  /// never takes the sheet.
  final String? error;
  final Widget? footer;

  /// A button in the [footer] is at work, so the rest takes no taps and no
  /// typing. It keeps its look and still scrolls. A swipe, a tap outside and
  /// Back wait too: a closed sheet could not say that it failed.
  final bool busy;

  /// A sheet stands on the bottom edge of the screen, so it is square there.
  static const corners = BorderRadius.vertical(
    top: Radius.circular(CatchRadius.xl),
  );

  /// As wide as the screen, up to a phone's reading width.
  static const width = BoxConstraints(maxWidth: CatchLayout.maxContentWidth);

  /// The room under the last thing in the sheet, clear of [obstruction]: the
  /// phone's home indicator, unless the keyboard covers it.
  static double bottomPadding(double obstruction) => math.max(
    CatchLayout.sheetBottomPadding,
    obstruction + CatchLayout.sheetBottomSafeAreaGap,
  );

  @override
  Widget build(BuildContext context) {
    final header = this.header;
    final error = this.error;
    final footer = this.footer;
    final media = MediaQuery.maybeOf(context);
    final keyboard = media?.viewInsets.bottom ?? 0.0;
    final surface = CatchTokens.of(context).surface;
    return PopScope(
      canPop: !busy,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mediaHeight = media?.size.height ?? 0.0;
          final viewportHeight = mediaHeight > 0
              ? mediaHeight
              : constraints.maxHeight;
          final availableHeight = math.min(
            constraints.hasBoundedHeight
                ? constraints.maxHeight
                : viewportHeight,
            viewportHeight - (media?.padding.top ?? 0.0),
          );
          final height =
              math.max(0.0, availableHeight - keyboard) *
              CatchLayout.sheetViewportMaxHeightFraction;
          final foot = error == null && footer == null
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: CatchSpacing.s3,
                  children: [
                    if (error != null)
                      ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: height / 3),
                        child: SingleChildScrollView(
                          primary: false,
                          child: CatchNotice.inline(
                            body: error,
                            tone: CatchNoticeTone.danger,
                          ),
                        ),
                      ),
                    ?footer,
                  ],
                );
          final pinned =
              foot != null &&
              height >=
                  CatchLayout.sheetPinnedFooterMinHeight *
                      MediaQuery.textScalerOf(context).scale(1);
          final bottom = bottomPadding(
            (media?.viewPadding.bottom ?? 0.0) - keyboard,
          );
          // The keyboard's height stays outside the sheet, so what is typed in
          // never has to be scrolled out from behind it.
          return Padding(
            padding: EdgeInsets.only(bottom: keyboard),
            child: ConstrainedBox(
              constraints: width.copyWith(maxHeight: height),
              child: CatchSheetScope(
                child: ClipRRect(
                  borderRadius: corners,
                  child: CatchPaintSurface(
                    emphasis: CatchSurfaceEmphasis.floating,
                    duration: Duration.zero,
                    borderRadius: corners,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // The same widgets with or without the footer under
                        // them: a field keeps its cursor when the keyboard
                        // leaves too little room for it.
                        Flexible(
                          child: Stack(
                            fit: StackFit.passthrough,
                            children: [
                              SingleChildScrollView(
                                key: const ValueKey('catch-sheet-scroll'),
                                child: RepaintBoundary(
                                  child: Padding(
                                    key: const ValueKey<String>(
                                      'catch-bottom-sheet-content-padding',
                                    ),
                                    padding: EdgeInsets.fromLTRB(
                                      CatchLayout.sheetHorizontalPadding,
                                      CatchLayout.sheetTopPadding,
                                      CatchLayout.sheetHorizontalPadding,
                                      pinned
                                          ? CatchLayout.sheetFooterGap
                                          : bottom,
                                    ),
                                    child: AbsorbPointer(
                                      absorbing: busy,
                                      child: ExcludeFocus(
                                        excluding: busy,
                                        // The header's link takes its taps
                                        // outside the title's line too.
                                        child: CatchOverhangStack(
                                          direction: Axis.vertical,
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            const CatchSheetDragIndicator(),
                                            const SizedBox(
                                              height: CatchLayout
                                                  .sheetGrabberBottomMargin,
                                            ),
                                            if (header != null) ...[
                                              header,
                                              const SizedBox(
                                                height: CatchLayout
                                                    .sheetHeaderBodyGap,
                                              ),
                                            ],
                                            child,
                                            if (foot != null && !pinned) ...[
                                              const SizedBox(
                                                height:
                                                    CatchLayout.sheetFooterGap,
                                              ),
                                              foot,
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (pinned)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  height: CatchLayout.sheetFooterGap,
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            surface.withValues(
                                              alpha: CatchOpacity.none,
                                            ),
                                            surface,
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (pinned)
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              CatchLayout.sheetHorizontalPadding,
                              0,
                              CatchLayout.sheetHorizontalPadding,
                              bottom,
                            ),
                            child: foot,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
