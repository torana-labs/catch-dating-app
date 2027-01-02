import 'package:material_ui/material_ui.dart';

/// One destination. The same list draws the bottom bar, the rail and the
/// sidebar.
class CatchTabBarItem<T> {
  const CatchTabBarItem({
    required this.id,
    required this.icon,
    required this.label,
    this.iconWidget,
    this.activeIconWidget,
    this.avatar,
    this.badgeCount = 0,
    this.onLongPress,
    this.semanticValue,
    this.semanticHint,
  });

  final T id;
  final IconData icon;
  final Widget? iconWidget;
  final Widget? activeIconWidget;

  /// Draws the destination as an avatar in place of [icon]: the organizer
  /// the app acts as, with a ring when the destination is selected.
  final CatchTabBarAvatar? avatar;
  final String label;
  final int badgeCount;
  final VoidCallback? onLongPress;
  final String? semanticValue;
  final String? semanticHint;
}

/// Who a destination stands for, drawn as its avatar: a photo or logo, else
/// initials taken from [name].
@immutable
class CatchTabBarAvatar {
  const CatchTabBarAvatar({required this.name, this.photoUrl});

  final String name;
  final String? photoUrl;
}

/// Where the navigation sits. `auto` follows the CatchRoot size class: a
/// bottom bar under 600, a rail from 600 and a sidebar from 840.
enum CatchTabBarPlacement { auto, bottom, rail, sidebar }

/// The one primary action of a rail or sidebar: "New event".
@immutable
class CatchTabBarAction {
  const CatchTabBarAction({required this.label, this.icon, this.onPressed});

  /// The sidebar button's label, and the rail button's tooltip.
  final String label;

  /// Null draws the add icon.
  final IconData? icon;
  final VoidCallback? onPressed;
}
