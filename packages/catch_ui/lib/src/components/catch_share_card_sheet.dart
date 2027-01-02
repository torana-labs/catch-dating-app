import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_notice.dart';
import 'package:catch_ui/src/components/catch_notice_tone.dart';
import 'package:catch_ui/src/components/catch_sheet_layout.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:catch_ui/src/primitives/catch_sheet_drag_indicator.dart';
import 'package:material_ui/material_ui.dart';

/// Presentation-only card preview and share action.
///
/// The caller owns capture, sharing state and platform export, and says in
/// [error] why a share failed.
/// [onShare] receives the button context so an app adapter can anchor native UI.
class CatchShareCardSheet extends StatelessWidget {
  const CatchShareCardSheet({
    super.key,
    required this.media,
    required this.captureKey,
    required this.buttonLabel,
    required this.footnote,
    required this.onShare,
    this.isSharing = false,
    this.error,
    this.maxWidth = CatchLayout.richShareCardWidth,
  });

  static const cardPreviewKey = ValueKey('rich_share_card_sheet.card_preview');
  static const shareButtonKey = ValueKey('rich_share_card_sheet.share_button');

  final Widget media;
  final GlobalKey captureKey;
  final String buttonLabel;
  final String footnote;
  final ValueChanged<BuildContext> onShare;
  final bool isSharing;

  /// Why the card was not shared, over the button.
  final String? error;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);

    // A sheet like any other, so the words under the card can be read whatever
    // the page behind shows.
    return CatchPaintSurface(
      emphasis: CatchSurfaceEmphasis.floating,
      borderRadius: CatchSheetLayout.corners,
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.only(
            left: CatchSpacing.s4,
            right: CatchSpacing.s4,
            top: CatchSpacing.s4,
            bottom:
                MediaQuery.viewInsetsOf(context).bottom +
                MediaQuery.paddingOf(context).bottom +
                CatchSpacing.s4,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CatchSheetDragIndicator(),
              gapH16,
              RepaintBoundary(
                key: captureKey,
                child: ConstrainedBox(
                  key: cardPreviewKey,
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  // The card is a picture other people get, so it looks the same
                  // whatever text size this phone uses.
                  child: MediaQuery.withNoTextScaling(child: media),
                ),
              ),
              gapH12,
              Text(
                footnote,
                textAlign: TextAlign.center,
                style: CatchTextStyles.supporting(context, color: t.ink2),
              ),
              gapH16,
              if (error case final error?) ...[
                CatchNotice.inline(body: error, tone: CatchNoticeTone.danger),
                gapH12,
              ],
              Builder(
                builder: (buttonContext) => CatchButton(
                  key: shareButtonKey,
                  label: buttonLabel,
                  fullWidth: true,
                  status: (isSharing)
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  leading: Icon(
                    CatchIcons.platformShare(
                      platform: Theme.of(context).platform,
                    ),
                  ),
                  onPressed: () => onShare(buttonContext),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
