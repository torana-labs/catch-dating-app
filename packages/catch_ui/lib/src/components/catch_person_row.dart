import 'package:catch_ui/src/components/catch_avatar.dart';
import 'package:catch_ui/src/components/catch_avatar_variant.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_checkbox_input.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_index_row_parts.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:flutter/widgets.dart';

/// One person in a list: their picture, their name with at most one badge,
/// and a line about them.
///
/// It ends in a chevron when it opens the person, after a short [value] when
/// there is one, or in one [action] for something else, such as Unblock. With
/// none of them it is only to read.
class CatchPersonRow extends StatelessWidget {
  const CatchPersonRow({
    super.key,
    required this.name,
    this.imageUrl,
    this.square = false,
    this.support,
    this.preview,
    this.badge,
    this.unread = false,
    this.onTap,
    this.value,
    this.action,
    this.secondAction,
    this.selected = false,
    this.semanticLabel,
  }) : _picks = false,
       assert(
         support == null || preview == null,
         'A person row has a line about them or what they wrote, not both.',
       ),
       assert(
         secondAction == null || action != null,
         'A second action follows a first one.',
       ),
       assert(
         value == null || action == null,
         'A person row ends in a value or an action, not both.',
       ),
       onChanged = null;

  /// One person to pick or leave, in a list where several can be picked. It
  /// ends in a checkbox, and tapping anywhere on the row changes it.
  const CatchPersonRow.pick({
    super.key,
    required this.name,
    required this.selected,
    required this.onChanged,
    this.support,
    this.badge,
  }) : imageUrl = null,
       square = false,
       preview = null,
       unread = false,
       semanticLabel = null,
       onTap = null,
       value = null,
       action = null,
       secondAction = null,
       _picks = true;

  /// Null or blank when it is not known: the row then says so in the kit's own
  /// words, with a person icon where the picture goes.
  final String? name;

  /// Their photo; null draws their initials.
  final String? imageUrl;

  /// A group or an organizer, whose picture is a square.
  final bool square;

  /// A line about them. It wraps and is never cut.
  final String? support;

  /// What they wrote last, on two lines at most: the rest is behind the row.
  final String? preview;
  final CatchIndexRowBadge? badge;

  /// They wrote something nobody has read: the name is bold, with a dot at the
  /// end.
  final bool unread;

  /// Opens the person.
  final VoidCallback? onTap;

  /// A time or an amount: when they last wrote, what they paid.
  final String? value;

  /// One small button in place of the chevron, or the answers about them.
  final CatchRowEndButtons? action;

  /// The other thing there is to do about this one person, such as Call beside
  /// Back. It stands under their line as a quiet button.
  final CatchRowEndAction? secondAction;

  /// The person is picked, or open in the pane beside the list.
  final bool selected;

  /// The full words for a screen reader, where the row shows less.
  final String? semanticLabel;

  /// Picks or leaves the person; null while that can't change.
  final ValueChanged<bool>? onChanged;
  final bool _picks;

  @override
  Widget build(BuildContext context) {
    final name = this.name?.trim() ?? '';
    final pictured = name.isNotEmpty || (imageUrl?.isNotEmpty ?? false);
    final shown = name.isEmpty ? CatchCopyScope.of(context).noName : name;
    final onChanged = this.onChanged;
    final pick = onChanged == null
        ? null
        : () {
            catchSelectionHaptic();
            onChanged(!selected);
          };
    final row = CatchIndexRow(
      title: shown,
      // A name is never cut for being long.
      titleMaxLines: 3,
      leading: pictured
          ? CatchAvatar.system(
              size: CatchAvatarSize.md,
              name: name,
              imageUrl: imageUrl,
              variant: square
                  ? CatchAvatarVariant.square
                  : CatchAvatarVariant.circle,
            )
          : null,
      icon: pictured ? null : CatchIcons.person,
      subtitle: preview,
      meta: support,
      badge: badge,
      semanticLabel: semanticLabel,
      emphasis: unread
          ? CatchIndexRowEmphasis.unread
          : CatchIndexRowEmphasis.regular,
      // The checkbox says it is picked, so the row needs no fill of its own.
      selected: selected && !_picks,
      onTap: _picks ? pick : onTap,
      footer: switch (secondAction) {
        final second? => Listener(
          onPointerDown: CatchRowPressSurface.shieldPress,
          child: CatchButton(
            key: second.key,
            label: second.label,
            semanticsLabel: second.semanticLabel,
            variant: CatchButtonVariant.quiet,
            status: second.busy
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: second.onPressed,
          ),
        ),
        null => null,
      },
      end: _picks
          ? CatchRowEnd.control(
              CatchCheckboxInput.mark(value: selected, enabled: pick != null),
            )
          : action ??
                (value != null
                    ? CatchRowEnd.value(value)
                    : onTap == null
                    ? const CatchRowEnd.none()
                    : const CatchRowEnd.opens()),
    );
    if (!_picks) return row;
    // One checkbox to a screen reader, not a button beside a checkbox.
    return Semantics(
      container: true,
      checked: selected,
      enabled: pick != null,
      label: [shown, ?badge?.label, ?support].join(', '),
      onTap: pick,
      child: ExcludeSemantics(child: row),
    );
  }
}
