import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_avatar.dart';
import 'package:catch_ui/src/components/catch_avatar_initials.dart';
import 'package:catch_ui/src/components/catch_avatar_viewport.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:material_ui/material_ui.dart';

/// The initials layer of an avatar; its parent owns clipping, photos and status.
/// People keep their palette colour; no initials leave a quiet tile.
class CatchAvatarInitialsSurface extends StatelessWidget {
  const CatchAvatarInitialsSurface({
    super.key,
    required this.name,
    required this.size,
    this.initials,
  });

  final String name;
  final double size;
  final String? initials;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final label = initials ?? catchAvatarInitialsOf(name);
    // A person's initials sit on their palette colour, the same for them
    // everywhere, as the system Avatar draws them; no initials keep a quiet
    // tile.
    final (personFill, personInk) = label.isEmpty
        ? (t.tile, t.ink2)
        : CatchAvatarColor.of(name).resolve(t);

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: personFill),
        if (label.isNotEmpty)
          CatchAvatarViewport.label(
            size: size,
            child: Text(
              label,
              style: CatchTextStyles.avatarInitials(
                context,
                size: size * CatchLayout.personAvatarInitialsScale,
                color: personInk,
              ),
            ),
          ),
      ],
    );
  }
}
