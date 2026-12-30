import 'package:catch_tokens/generated/catch_design_tokens.g.dart';
import 'package:catch_tokens/src/primitives/catch_spacing.dart';
import 'package:catch_tokens/src/semantic/catch_opacity.dart';
import 'package:catch_tokens/src/semantic/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Minimal elevation tokens. Most Catch surfaces should use a hairline border;
/// use shadows only when UI actually floats above content.
abstract final class CatchElevation {
  static const List<BoxShadow> none = <BoxShadow>[];

  /// Physical lift for circular floating controls over media.
  static const double physicalControl = 3.0;

  /// Handoff floating icon-button shadow for controls over photos and maps.
  static const List<BoxShadow> iconButtonFloat = <BoxShadow>[
    BoxShadow(
      color: Color.fromRGBO(26, 20, 16, 0.18),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];

  /// Toggle knob shadow from the handoff control primitive.
  static const List<BoxShadow> toggleKnob = <BoxShadow>[
    BoxShadow(
      color: Color.fromRGBO(0, 0, 0, 0.25),
      blurRadius: 3,
      offset: Offset(0, 1),
    ),
  ];

  /// Floating block: popovers, the booking card, pinned bars.
  static List<BoxShadow> float(Brightness brightness) =>
      brightness == Brightness.dark
      ? GeneratedCatchThemeElevationTokens.darkFloat
      : GeneratedCatchThemeElevationTokens.lightFloat;

  /// [iconButtonFloat] around a see-through piece: only outside its edge, where
  /// it would otherwise darken what shows through. [shown] fades it in.
  static List<BoxShadow> glass({double shown = 1}) => [
    for (final shadow in iconButtonFloat)
      BoxShadow(
        color: shadow.color.withValues(alpha: shadow.color.a * shown),
        blurRadius: shadow.blurRadius,
        offset: shadow.offset,
        blurStyle: BlurStyle.outer,
      ),
  ];

  /// Bottom sheets and docks over content.
  static List<BoxShadow> sheet(Brightness brightness) =>
      brightness == Brightness.dark
      ? GeneratedCatchThemeElevationTokens.darkSheet
      : GeneratedCatchThemeElevationTokens.lightSheet;

  /// Dialogs and toasts.
  static List<BoxShadow> dialog(Brightness brightness) =>
      brightness == Brightness.dark
      ? GeneratedCatchThemeElevationTokens.darkDialog
      : GeneratedCatchThemeElevationTokens.lightDialog;

  /// Alias of the day [float]; P7 deletes it.
  static const List<BoxShadow> card = GeneratedCatchElevationTokens.card;

  /// Alias of the day [float]; P7 deletes it. Its readers are floating controls
  /// and popovers, and the sheet shadow points up.
  static const List<BoxShadow> raised = GeneratedCatchElevationTokens.raised;

  /// Alias of the day [dialog]; P7 deletes it.
  static const List<BoxShadow> overlay = GeneratedCatchElevationTokens.overlay;

  static List<BoxShadow> focusRing(CatchTokens t) => <BoxShadow>[
    BoxShadow(color: t.primarySoft, spreadRadius: CatchSpacing.micro3),
  ];

  /// Exact active-field lift from the Field handoff. Field rows deliberately
  /// use one shadow layer so the pressed-to-focused handoff reads as one tile
  /// instead of two competing elevations.
  static List<BoxShadow> fieldActive(Brightness brightness) =>
      brightness == Brightness.dark
      ? GeneratedCatchThemeElevationTokens.darkFieldActive
      : GeneratedCatchThemeElevationTokens.lightFieldActive;

  /// The soft drop under a map pin's label.
  static final List<BoxShadow> mapPin = <BoxShadow>[
    BoxShadow(
      color: CatchTokens.editorialBlack.withValues(
        alpha: CatchOpacity.subtleBorder,
      ),
      blurRadius: CatchSpacing.micro6,
      offset: const Offset(0, CatchSpacing.micro2),
    ),
  ];

  /// A hard ring of [color] drawn [width] outside a shape, with no blur.
  static List<BoxShadow> ring(Color color, double width) => <BoxShadow>[
    BoxShadow(color: color, spreadRadius: width),
  ];
}
