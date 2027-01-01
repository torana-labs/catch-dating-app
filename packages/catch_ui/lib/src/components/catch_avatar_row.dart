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
    this.borderColor,
    this.limit = 4,
    this.showOverflowCount = true,
  });

  final List<CatchPersonAvatarItem> items;
  final String Function(int) countLabelBuilder;
  final int? totalCount;
  final double size;
  final Color? borderColor;
  final int limit;
  final bool showOverflowCount;

  static const double _overlap = 9;
  static const double _borderWidth = 2;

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
          borderWidth: _borderWidth,
          borderColor: borderColor ?? CatchTokens.of(context).surface,
        ),
      if (showOverflowCount && overflow > 0)
        CatchAvatar.count(
          size: size,
          count: overflow,
          countLabelBuilder: countLabelBuilder,
          borderWidth: _borderWidth,
          borderColor: borderColor ?? CatchTokens.of(context).surface,
        ),
    ];
    if (avatars.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: size,
      width: size + (avatars.length - 1) * (size - _overlap),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < avatars.length; i++)
            Positioned(left: i * (size - _overlap), child: avatars[i]),
        ],
      ),
    );
  }
}
