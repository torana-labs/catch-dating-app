import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the host can do with the form's link: copy it or the code that embeds
/// the form, send it on WhatsApp, or hand it to another app.
enum HostFormShareTarget { link, embed, whatsapp, apps }

/// Sharing a form: its link and its embed code, each with Copy, then the two
/// ways to send the link on.
class HostFormShareBody extends StatelessWidget {
  const HostFormShareBody({
    super.key,
    required this.url,
    required this.onShare,
    this.failure,
  });

  /// The form's public link; null while it is read.
  final String? url;
  final ValueChanged<HostFormShareTarget> onShare;

  /// What the last press could not do, and why in the host's words.
  final (HostFormShareTarget, String)? failure;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<String>(
      data: switch (url) {
        null => const CatchData.loading(),
        final url => CatchData.ready(url),
      },
      sample: CatchSkeleton.sampleDescriptionText,
      sectionsBuilder: (url) {
        final rows = {
          HostFormShareTarget.link: CatchFactRow(
            label: l10n.hostFormsShareLink,
            value: _display(url),
            action: CatchRowEndAction(
              key: const ValueKey<String>('host-form-share-link'),
              label: l10n.hostFormsShareCopy,
              semanticLabel: l10n.hostFormsShareCopyLink,
              onPressed: () => onShare(HostFormShareTarget.link),
            ),
          ),
          HostFormShareTarget.embed: CatchFactRow(
            label: l10n.hostFormsShareEmbed,
            value: l10n.hostFormsShareEmbedHelp,
            action: CatchRowEndAction(
              key: const ValueKey<String>('host-form-share-embed'),
              label: l10n.hostFormsShareCopy,
              semanticLabel: l10n.hostFormsShareCopyEmbed,
              onPressed: () => onShare(HostFormShareTarget.embed),
            ),
          ),
          HostFormShareTarget.whatsapp: CatchLinkRow(
            key: const ValueKey<String>('host-form-share-whatsapp'),
            title: l10n.hostFormsShareWhatsapp,
            icon: CatchIcons.chat,
            onTap: () => onShare(HostFormShareTarget.whatsapp),
          ),
          HostFormShareTarget.apps: CatchLinkRow(
            key: const ValueKey<String>('host-form-share-apps'),
            title: l10n.hostFormsShareApps,
            icon: CatchIcons.share,
            onTap: () => onShare(HostFormShareTarget.apps),
          ),
        };
        return [
          for (final group in const [
            [HostFormShareTarget.link, HostFormShareTarget.embed],
            [HostFormShareTarget.whatsapp, HostFormShareTarget.apps],
          ])
            CatchSection(
              children: [
                for (final target in group) ...[
                  if (failure case (
                    final failed,
                    final reason,
                  ) when failed == target)
                    CatchNotice.inline(
                      body: reason,
                      tone: CatchNoticeTone.danger,
                    ),
                  rows[target]!,
                ],
              ],
            ),
        ];
      },
    );
  }

  /// The link without its scheme or trailing slash, as people read it.
  static String _display(String url) => url
      .replaceFirst(RegExp('^https?://'), '')
      .replaceFirst(RegExp(r'/$'), '');
}
