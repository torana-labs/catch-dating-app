part of 'catch_button.dart';

// What a button can be: its weight, size, tone and state.

/// D20 variants. `quiet` is the unboxed action; `light` is primary on a dark
/// ground until dark scopes carry their own primary.
enum CatchButtonVariant { primary, secondary, quiet, danger, light }

enum CatchButtonSize { sm, md, lg }

/// Retiring: both modes draw the button's 10 px corners; the D20 rename
/// removes it.
enum CatchButtonMode { pill, rounded }

enum CatchButtonStatus { idle, loading }

enum CatchButtonTone { primary, neutral, danger }

/// Meaning determines footer emphasis; features do not choose its paint.
enum CatchButtonEmphasis { dismiss, alternative, commit }
