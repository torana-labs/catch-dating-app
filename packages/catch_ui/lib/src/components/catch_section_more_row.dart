// catch_ui: internal
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_failure_marker.dart';
import 'package:catch_ui/src/components/catch_index_row_band.dart';
import 'package:catch_ui/src/components/catch_row_text_layout.dart';
import 'package:catch_ui/src/components/catch_section_more.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:catch_ui/src/primitives/catch_loading_indicator.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:flutter/widgets.dart';

/// The row a `CatchSection` ends in when its list has [more].
///
/// It sits in the list's box as one more row and reads as the link beside a
/// heading does, so it is never taken for a thing on the list.
class CatchSectionMoreRow extends StatelessWidget {
  CatchSectionMoreRow(this.more) : super(key: more.key);

  final CatchSectionMore more;

  @override
  Widget build(BuildContext context) {
    final loading = more.status == CatchButtonStatus.loading;
    final error = more.error;
    final onTap = loading ? null : more.onPressed;
    final row = Builder(
      builder: (context) => Semantics(
        button: true,
        enabled: !loading,
        // Said as it happens, like any failure.
        liveRegion: error != null,
        label: [?error, more.label].join(', '),
        onTap: onTap,
        child: ExcludeSemantics(
          child: CatchRowPressSurface(
            onTap: onTap,
            bandBuilder: (context, width) =>
                catchIndexRowBand(context, width, tileBleed: CatchSpacing.s3),
            // The press surface keeps a target's height only while it takes a
            // tap; the row keeps it while it loads too.
            child: Container(
              alignment: AlignmentDirectional.centerStart,
              constraints: BoxConstraints(
                minHeight: CatchPlatformTokens.minimumInteractiveExtent,
              ),
              padding: const EdgeInsets.symmetric(vertical: CatchSpacing.s3),
              child: CatchRowTextLayout(
                child: Row(
                  spacing: CatchSpacing.s3,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (error != null)
                            CatchText(
                              error,
                              variant: CatchTextVariant.bodySmall,
                              tone: CatchTextTone.danger,
                            ),
                          Text(
                            more.label,
                            style: CatchTextStyles.sectionAction(context),
                          ),
                        ],
                      ),
                    ),
                    if (loading)
                      CatchLoadingIndicator.inline(
                        color: CatchTokens.of(context).ink2,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return CatchFailureMarker(
      failed: error != null,
      child: RepaintBoundary(
        child: CatchBoxScope.of(context)
            ? row
            : CatchSectionSurface(child: row),
      ),
    );
  }
}
