import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_avatar.dart';
import 'package:catch_ui/src/components/catch_person_avatar_item.dart';
import 'package:material_ui/material_ui.dart';

/// An overlapping row of avatars and caller-formatted overflow.
///
/// [limit] caps the identity slots; an enabled overflow count adds one final
/// avatar. Clipping and identity rendering belong to [CatchAvatar].
class CatchAvatarRow extends StatelessWidget {
  const CatchAvatarRow({
    super.key,
    required this.items,
    required this.countLabelBuilder,
    this.totalCount,
    this.size = 32,
    this.overlap = 9,
    this.borderWidth = 2,
    this.borderColor,
    this.limit = 4,
    this.obscured = false,
    this.showOverflowCount = true,
  });

  final List<CatchPersonAvatarItem> items;
  final String Function(int) countLabelBuilder;
  final int? totalCount;
  final double size;
  final double overlap;
  final double borderWidth;
  final Color? borderColor;
  final int limit;
  final bool obscured;
  final bool showOverflowCount;

  @override
  Widget build(BuildContext context) {
    final shown = items.take(limit).toList();
    final count = totalCount ?? items.length;
    final overflow = count - shown.length;
    final avatars = <Widget>[
      for (final item in shown)
        CatchAvatar(
          size: size,
          name: item.name,
          imageUrl: item.imageUrl,
          initials: item.initials,
          borderWidth: borderWidth,
          borderColor: borderColor ?? CatchTokens.of(context).surface,
          obscured: obscured,
        ),
      if (showOverflowCount && overflow > 0)
        CatchAvatar.count(
          size: size,
          count: overflow,
          countLabelBuilder: countLabelBuilder,
          borderWidth: borderWidth,
          borderColor: borderColor ?? CatchTokens.of(context).surface,
        ),
    ];
    if (avatars.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: size,
      width: size + (avatars.length - 1) * (size - overlap),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < avatars.length; i++)
            Positioned(left: i * (size - overlap), child: avatars[i]),
        ],
      ),
    );
  }
}
