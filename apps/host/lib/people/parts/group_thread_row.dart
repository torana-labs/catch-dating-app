import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Everything sent to one audience, as one row among the host's
/// conversations: a grey rounded square with its initials (circles are
/// people), the audience, the latest message, and at the end its time over
/// how many people it went to.
class HostGroupThreadRow extends StatelessWidget {
  const HostGroupThreadRow({
    super.key,
    required this.name,
    required this.markName,
    required this.preview,
    required this.time,
    required this.size,
    required this.onTap,
    this.selected = false,
  });

  final String name;

  /// What the mark's initials come from: the event or audience alone.
  final String markName;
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
    // At large text the end column would leave the name no room, so its
    // facts go under the message.
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    return CatchIndexRow(
      title: name,
      // The end of the name says who it went to, so it wraps, never cuts.
      titleMaxLines: 2,
      subtitle: preview,
      leading: CatchAvatar.monogram(
        size: CatchAvatarSize.md.extent,
        name: markName,
        ground: CatchBandGround.paper,
        variant: CatchAvatarVariant.square,
      ),
      meta: stacked ? [time, ?size].join(' · ') : null,
      semanticLabel: [name, preview, time, ?size].join(', '),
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
