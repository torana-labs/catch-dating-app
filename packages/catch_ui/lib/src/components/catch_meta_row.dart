import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:material_ui/material_ui.dart';

/// One compact fact: an icon and its label across the full width.
///
/// A passive information row, without navigation.
class CatchMetaRow extends StatelessWidget {
  const CatchMetaRow({
    super.key,
    required this.icon,
    required this.label,
    this.color,
    this.labelColor,
    this.maxLines = 1,
  });

  final IconData icon;
  final String label;
  final Color? color;
  final Color? labelColor;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return Row(
      children: [
        Icon(icon, size: CatchIconSize.sm, color: color ?? t.primary),
        gapW6,
        Expanded(
          child: Text(
            label,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: CatchTextStyles.statusLabel(
              context,
              color: labelColor ?? t.ink2,
            ),
          ),
        ),
      ],
    );
  }
}
