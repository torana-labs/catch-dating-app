import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_avatar.dart';
import 'package:catch_ui/src/components/catch_count_badge.dart';
import 'package:catch_ui/src/components/catch_navigation_button_status.dart';
import 'package:catch_ui/src/components/catch_tab_bar_item.dart';
import 'package:catch_ui/src/foundations/catch_text_styles.dart';
import 'package:material_ui/material_ui.dart';

/// One destination of the bottom bar.
///
/// Route ownership stays with the caller. Shared indicators distinguish a
/// temporary pointer preview from the destination still selected by the route.
class CatchNavigationButton<T> extends StatelessWidget {
  /// Bottom-bar destination whose parent owns the moving indicator and haptic.
  const CatchNavigationButton.sharedIndicator({
    super.key,
    required this.item,
    required this.status,
    required this.showSelectedLabel,
    this.onTap,
    this.onTapDown,
    this.onTapCancel,
    this.onHoverChanged,
    this.onFocusChanged,
    this.onLongPress,
  });

  final CatchTabBarItem<T> item;
  final CatchNavigationButtonStatus status;

  /// The bottom-bar label's text scaler: the reader's own, capped where the
  /// label stops growing.
  static TextScaler labelScalerOf(BuildContext context) =>
      MediaQuery.textScalerOf(
        context,
      ).clamp(maxScaleFactor: CatchLayout.tabBarLabelMaxTextScale);

  /// How much larger than 12 px the bottom-bar label draws, after the cap.
  static double labelScaleOf(BuildContext context) =>
      labelScalerOf(context).scale(CatchLayout.tabBarLabelFontSize) /
      CatchLayout.tabBarLabelFontSize;

  /// The bottom bar's height for the reader's text size: the label line
  /// grows with the label, so it never clips.
  static double barExtentOf(BuildContext context) =>
      CatchLayout.tabBarExtentFor(labelScaleOf(context));

  bool get selected => switch (status) {
    CatchNavigationButtonStatus.selected ||
    CatchNavigationButtonStatus.preview => true,
    _ => false,
  };

  bool get semanticSelected => switch (status) {
    CatchNavigationButtonStatus.selected ||
    CatchNavigationButtonStatus.retainedSelection => true,
    _ => false,
  };
  final VoidCallback? onTap;
  final GestureTapDownCallback? onTapDown;
  final VoidCallback? onTapCancel;
  final ValueChanged<bool>? onHoverChanged;
  final ValueChanged<bool>? onFocusChanged;
  final VoidCallback? onLongPress;
  final bool showSelectedLabel;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final color = selected ? t.ink : t.ink3;
    final icon = CatchCountBadge.navigationIcon(
      icon: selected ? item.activeIcon ?? item.icon : item.icon,
      color: color,
      count: item.badgeCount,
      child: switch (item.avatar) {
        final avatar? => CatchAvatar(
          size:
              CatchTabBarTokens.avatarExtent +
              (selected ? CatchTabBarTokens.avatarRing * 2 : 0),
          name: avatar.name,
          imageUrl: avatar.photoUrl,
          initials: avatar.initials,
          borderWidth: selected ? CatchTabBarTokens.avatarRing : 0,
          borderColor: t.ink,
        ),
        null =>
          selected ? item.activeIconWidget ?? item.iconWidget : item.iconWidget,
      },
    );
    // The system bottom bar: the icon where the bar's own pill sits, and the
    // label under it on every destination, bolder when selected.
    final labelScaler = CatchNavigationButton.labelScalerOf(context);
    final labelScale = CatchNavigationButton.labelScaleOf(context);
    final content = SizedBox(
      height: CatchLayout.tabBarExtentFor(labelScale),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            key: ValueKey<Object>('catch_tab_bar.pill.${item.id}'),
            width: CatchLayout.tabBarIconPillWidth,
            height: CatchLayout.tabBarIconPillHeight,
            child: Center(child: icon),
          ),
          const SizedBox(height: CatchLayout.tabBarIconLabelGap),
          SizedBox(
            height: CatchLayout.tabBarLabelLineFor(labelScale),
            child: KeyedSubtree(
              key: ValueKey('catch_tab_bar.label.${item.label}'),
              child: Text(
                item.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                // The line grows with the label up to the cap, and the bar
                // grows with the line, so descenders are never clipped.
                textScaler: labelScaler,
                style:
                    CatchTextStyles.navigationLabel(
                      context,
                      color: selected || showSelectedLabel ? t.ink : t.ink2,
                    ).copyWith(
                      fontSize: CatchLayout.tabBarLabelFontSize,
                      height: CatchLayout.tabBarLabelLineHeight,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
              ),
            ),
          ),
        ],
      ),
    );

    final longPress = onLongPress ?? item.onLongPress;
    // One node carries the name and every action. Left to the InkWell, a long
    // press would split them: a name without a tap, a tap without a name.
    return Semantics(
      container: true,
      button: true,
      selected: semanticSelected,
      label: item.label,
      value: item.semanticValue,
      hint: item.semanticHint,
      onTap: onTap,
      onLongPress: longPress,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          excludeFromSemantics: true,
          onTap: onTap,
          onTapDown: onTapDown,
          onTapCancel: onTapCancel,
          onLongPress: longPress,
          onHover: onHoverChanged,
          onFocusChange: onFocusChanged,
          customBorder: const StadiumBorder(),
          splashFactory: NoSplash.splashFactory,
          overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
          child: ExcludeSemantics(child: Center(child: content)),
        ),
      ),
    );
  }
}
