import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_menu_item.dart';
import 'package:catch_ui/src/components/catch_row_text_layout.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:catch_ui/src/primitives/catch_box_scope.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:material_ui/material_ui.dart';

class CatchMenuRow<T> extends StatelessWidget {
  const CatchMenuRow({super.key, required this.item, required this.onSelected})
    : _sheet = false;

  /// Sheet rows align with their heading and wrap at large text sizes.
  const CatchMenuRow.sheet({
    super.key,
    required this.item,
    required this.onSelected,
  }) : _sheet = true;

  final bool _sheet;

  final CatchMenuItem<T> item;
  final void Function(T value, CatchMenuItem<T> item)? onSelected;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final color = _menuItemColor(t, item);
    final onTap = item.enabled
        ? () {
            item.onSelected?.call(item.value);
            onSelected?.call(item.value, item);
          }
        : null;

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          item.label,
          maxLines: _sheet ? null : 2,
          overflow: _sheet ? null : TextOverflow.ellipsis,
          style: _sheet
              ? CatchTextStyles.bodyInput(context, color: color)
              : CatchTextStyles.titleS(context, color: color),
        ),
        if (item.sublabel != null && item.sublabel!.trim().isNotEmpty) ...[
          const SizedBox(height: CatchSpacing.micro2),
          Text(
            item.sublabel!,
            maxLines: _sheet ? null : 2,
            overflow: _sheet ? null : TextOverflow.ellipsis,
            style: CatchTextStyles.bodyS(context, color: t.ink3),
          ),
        ],
      ],
    );
    // In a box the row says where its text is, so the box leaves the same room
    // above and below it as around any other row.
    return Semantics(
      button: item.variant == CatchMenuItemVariant.action,
      enabled: item.enabled,
      selected: item.selected,
      inMutuallyExclusiveGroup: item.variant == CatchMenuItemVariant.choice,
      child: CatchRowPressSurface(
        onTap: onTap,
        semantics: CatchRowPressSurfaceMode.focus,
        // In a box the press runs to the box's sides; in a menu the row is
        // already as wide as the menu.
        bandBuilder: _sheet ? CatchIndexRow.bandFor : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: _sheet
                ? CatchPlatformTokens.minimumInteractiveExtent
                : CatchLayout.menuRowMinHeight,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: _sheet ? 0 : CatchSpacing.micro14,
              vertical: CatchLayout.menuRowVerticalPadding,
            ),
            child: Row(
              children: [
                if (item.icon != null) ...[
                  Icon(
                    item.icon,
                    size: CatchLayout.menuRowIconSize,
                    color: item.danger ? t.danger : t.ink2,
                  ),
                  const SizedBox(width: CatchLayout.menuRowGap),
                ],
                Expanded(
                  child: CatchBoxScope.of(context)
                      ? CatchRowTextLayout(child: copy)
                      : copy,
                ),
                if (item.selected) ...[
                  const SizedBox(width: CatchLayout.menuRowGap),
                  Icon(
                    CatchIcons.check,
                    size: CatchLayout.menuRowCheckSize,
                    color: t.ink,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Color _menuItemColor<T>(CatchTokens t, CatchMenuItem<T> item) {
  if (!item.enabled) return t.ink3;
  if (item.danger) return t.danger;
  return t.ink;
}
