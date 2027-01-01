import 'package:flutter/widgets.dart';

/// A widget that knows how wide it is with its label on one line.
///
/// A [CatchStack] row asks its children, and stacks them when one would not
/// have that width. So buttons side by side keep every label on one line.
///
/// [CatchStack]: CatchStack
abstract interface class CatchLineWidth {
  double lineWidthOf(BuildContext context);

  /// Whether it fills the width it is given, as it must once it is stacked.
  bool get fullWidth;
}
