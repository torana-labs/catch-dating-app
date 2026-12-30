import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_empty_reason.dart';
import 'package:catch_ui/src/components/catch_message_layout.dart';
import 'package:catch_ui/src/primitives/catch_icon.dart';
import 'package:flutter/widgets.dart';

/// A page that says where something stands: an application under review, an
/// update the app needs, an event still being set up.
///
/// Nothing is missing, so this is not an empty state, but it looks the same: a
/// message alone on a page has one shape.
class CatchStatusState extends StatelessWidget {
  const CatchStatusState({
    super.key,
    required IconData this.icon,
    required this.title,
    this.message,
    this.action,
  });

  /// Work the person is waiting for, that ends by itself. For a page that is
  /// only loading, draw its outline with `CatchSkeleton.page`.
  const CatchStatusState.working({
    super.key,
    required this.title,
    this.message,
    this.action,
  }) : icon = null;

  /// Null while work is under way: the spinner takes its place.
  final IconData? icon;
  final String title;
  final String? message;
  final CatchEmptyAction? action;

  @override
  Widget build(BuildContext context) => CatchMessageLayout(
    icon: icon,
    title: title,
    message: message,
    actions: [
      if (action case final action?)
        CatchButton(
          key: action.key,
          label: action.label,
          leading: switch (action.icon) {
            null => null,
            final icon => CatchIcon(icon),
          },
          variant: CatchButtonVariant.secondary,
          onPressed: action.onPressed,
        ),
    ],
  );
}
