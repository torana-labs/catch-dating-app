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
    final t = CatchTokens.of(context);
    final size = this.size;
    return CatchIndexRow(
      title: name,
      subtitle: preview,
      leading: CatchAvatar(
        size: CatchAvatarSize.md.extent,
        name: markName,
        variant: CatchAvatarVariant.square,
        colors: CatchAvatarColors(accent: t.tile, deep: t.ink, soft: t.tile),
      ),
      trailing: CatchStack(
        gap: CatchStackGap.g2,
        align: CatchStackAlign.end,
        children: [
          CatchText(
            time,
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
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
