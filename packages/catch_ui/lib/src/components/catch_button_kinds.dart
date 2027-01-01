part of 'catch_button.dart';

// What a button can be: its weight, size, tone and state.

/// `quiet` is words without a box: alone on its line they start where the
/// content starts. `light` is primary on a dark ground until dark scopes carry
/// their own primary.
enum CatchButtonVariant { primary, secondary, quiet, danger, light }

/// How tall a button is, which its place decides: [lg] is 48, on the page, in a
/// block and in the dock. [sm] is 36, in the fill of a row's button: at the end
/// of a row, in a notice, in a pane's header and in a toolbar.
///
/// Retiring: those pieces draw the small one themselves, so a screen names no
/// size. `old_ways.json` counts the screens that still do.
enum CatchButtonSize { sm, lg }

enum CatchButtonStatus { idle, loading }

enum CatchButtonTone { primary, neutral, danger }

/// Meaning determines footer emphasis; features do not choose its paint.
enum CatchButtonEmphasis { dismiss, alternative, commit }
