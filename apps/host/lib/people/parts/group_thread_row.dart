import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Everything sent to one audience, as one row among the host's
/// conversations: a grey rounded square with its initials (circles are
/// people), the name with a grey badge for the kind of audience, the latest
/// message, and at the end its time over how many people it went to.
class HostGroupThreadRow extends StatelessWidget {
  const HostGroupThreadRow({
    super.key,
    required this.name,
    required this.preview,
    required this.time,
    required this.size,
    required this.onTap,
    this.badge,
    this.selected = false,
  });

  /// The event's or audience's name alone; the mark takes its initials.
  final String name;

  /// Who of the event it goes to ("Guests"), or what kind of audience it is
  /// ("Saved group"); null when the name says it.
  final String? badge;
  final String preview;
  final String time;

  /// The caller's "28 people"; null when the size is not known.
  final String? size;
  final VoidCallback? onTap;

  /// The thread is open beside the list.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final size = this.size;
    final badge = this.badge;
    // At large text the end column would leave the name no room, so its
    // facts go under the message.
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    return CatchIndexRow(
      title: name,
      titleMaxLines: 2,
      badge: switch (badge) {
        final badge? => CatchIndexRowBadge(label: badge),
        null => null,
      },
      subtitle: preview,
      leading: CatchAvatar.monogram(
        size: CatchAvatarSize.md.extent,
        name: name,
        ground: CatchBandGround.paper,
        variant: CatchAvatarVariant.square,
      ),
      meta: stacked ? [time, ?size].join(' · ') : null,
      semanticLabel: [name, ?badge, preview, time, ?size].join(', '),
      trailing: stacked
          ? null
          : CatchStack(
              gap: CatchStackGap.g2,
              align: CatchStackAlign.end,
              children: [
                // The size a conversation's time has.
                CatchText(
                  time,
                  tone: CatchTextTone.secondary,
                  numeric: true,
                  maxLines: 1,
                ),
                if (size != null)
                  CatchText(
                    size,
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                  ),
              ],
            ),
      density: CatchIndexRowSize.compact,
      selected: selected,
      onTap: onTap,
    );
  }
}
