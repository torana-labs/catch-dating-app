part of 'catch_button.dart';

// What a button can be: its weight, tone and state.

/// `quiet` is words without a box: alone on its line they start where the
/// content starts. `light` is primary on a dark ground until dark scopes carry
/// their own primary.
enum CatchButtonVariant { primary, secondary, quiet, danger, light }

enum CatchButtonStatus { idle, loading }

enum CatchButtonTone { primary, neutral, danger }
