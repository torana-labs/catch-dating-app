import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_sheet_layout.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:material_ui/material_ui.dart';

/// A sheet with the card as it will be shared, and the button that shares it.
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
    return CatchSheetLayout(
      busy: isSharing,
      error: error,
      footer: Builder(
        builder: (buttonContext) => CatchButton(
          key: shareButtonKey,
          label: buttonLabel,
          fullWidth: true,
          status: isSharing
              ? CatchButtonStatus.loading
              : CatchButtonStatus.idle,
          leading: Icon(
            CatchIcons.platformShare(platform: Theme.of(context).platform),
          ),
          onPressed: () => onShare(buttonContext),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: CatchSpacing.s3,
        children: [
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
          Text(
            footnote,
            textAlign: TextAlign.center,
            style: CatchTextStyles.supporting(
              context,
              color: CatchTokens.of(context).ink2,
            ),
          ),
        ],
      ),
    );
  }
}
