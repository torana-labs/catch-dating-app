import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_adaptive_platform.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:flutter/widgets.dart';

/// The chevron that says something opens: at the end of a row, a menu line or
/// a section's link.
///
/// The icon's own clear space is trimmed, so the chevron ends exactly on the
/// edge its row ends on, in line with the text above and below it.
class CatchDisclosureIcon extends StatelessWidget {
  const CatchDisclosureIcon({super.key});

  /// The room the chevron takes once its clear space is trimmed.
  static const double width = CatchLayout.disclosureWidth;
  static const double _trim = CatchSpacing.micro3;

  /// Whether the platform's lists show chevrons; Android's do not.
  static bool shownIn(BuildContext context) => !usesAndroidLists(context);

  @override
  Widget build(BuildContext context) => !shownIn(context)
      ? const SizedBox.shrink()
      : SizedBox(
          width: width,
          height: CatchIconSize.control,
          child: OverflowBox(
            maxWidth: CatchIconSize.control,
            child: Transform.translate(
              offset: Offset(
                Directionality.of(context) == TextDirection.rtl
                    ? -_trim
                    : _trim,
                0,
              ),
              child: Icon(
                CatchIcons.disclosure,
                size: CatchIconSize.control,
                color: CatchTokens.of(context).ink3,
              ),
            ),
          ),
        );
}
