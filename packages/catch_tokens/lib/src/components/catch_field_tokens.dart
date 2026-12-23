import 'package:catch_tokens/generated/catch_design_tokens.g.dart';
import 'package:catch_tokens/src/primitives/catch_icon_size.dart';
import 'package:catch_tokens/src/primitives/catch_radius.dart';
import 'package:catch_tokens/src/primitives/catch_spacing.dart';
import 'package:catch_tokens/src/primitives/catch_stroke.dart';
import 'package:catch_tokens/src/semantic/catch_platform_tokens.dart';
import 'package:catch_tokens/src/semantic/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Layout constants for constraint-based sizing.
/// Exact component tokens for the canonical Field + FieldSection system.
///
/// Field geometry retains the shared row/lane owner. The label and value lanes
/// resolve from the platform profile, which follows `label-action` and
/// `body-input`; hints, errors, counters and captions read `body-meta`. The
/// lane extents derive from those metrics so typography changes also update
/// alignment.
abstract final class CatchFieldTokens {
  static const double rowHorizontalPadding = CatchSpacing.s4;
  static const double dividedRowBleed = CatchSpacing.micro10;
  static const double rowVerticalPadding = CatchSpacing.s3;
  static const double leadingIconExtent = CatchIconSize.md;
  static const double leadingGap = CatchSpacing.micro14;
  static const double textLaneInset = leadingIconExtent + leadingGap;

  /// Height of the label lane above a value.
  static double get captionExtent {
    final label = CatchPlatformTokens.typography.fieldLabel;
    return label.fontSize! * label.height!;
  }

  static double get valueLineExtent => valueFontSize * valueLineHeight;
  static const double supportingTopGap = CatchSpacing.micro6;

  // Outlined text entry, as every guest and host form board draws it: the
  // label sits above a bordered box that holds the value, hint and slots.
  static const double boxMinHeight = GeneratedCatchSizeTokens.fieldLg;
  // The box takes the button's 10 px corners.
  static const double boxRadius = CatchRadius.button;
  static const double boxBorderWidth = CatchStroke.control;
  static const double boxHorizontalPadding = CatchSpacing.micro14;
  static const double boxMultilineVerticalPadding = CatchSpacing.s3;
  static const double boxMultilineLineExtent = 22;
  static const double boxLabelGap = CatchSpacing.s2;
  static const double boxSlotGap = CatchSpacing.micro10;

  /// Row inset above and below an outlined box; two stacked boxes sit one
  /// form-field gap apart.
  static const double boxRowVerticalPadding =
      GeneratedCatchGapTokens.formField / 2;

  static const double trailingGap = CatchSpacing.s2;
  static const double disclosureGlyphExtent = CatchSpacing.s4;
  static const double largeGlyphExtent = CatchSpacing.micro18;
  static const double trailingValueMaxWidth = 160;
  static const double controlTopGap = CatchSpacing.micro10;
  static const double actionBarTopGap = CatchSpacing.s4;

  static const double chipHorizontalGap = CatchSpacing.s2;
  static const double chipVerticalGap = CatchSpacing.s2;
  static const double chipVisualMinHeight = 30;
  static const double chipRunSpacing = chipVerticalGap;
  static const double chipHorizontalPadding = CatchSpacing.micro14;
  static const double chipVerticalPadding = CatchSpacing.s2;
  static const double chipSelectedGlyphExtent = CatchSpacing.s3;
  static const double chipSelectedGlyphGap = CatchSpacing.micro6;

  static const double actionButtonHorizontalPadding = CatchSpacing.micro18;
  static const double actionButtonVerticalPadding = CatchSpacing.micro10;
  static const double actionButtonGap = CatchSpacing.s2;
  static const double actionButtonSpinnerGap = 7;

  static const double stepperHitExtent = CatchSpacing.s11;
  static const double stepperVisualExtent = CatchSpacing.s8;
  static const double stepperVisualEdgeInset =
      (stepperHitExtent - stepperVisualExtent) / 2;
  static const double stepperGap = CatchSpacing.s4;
  static const double stepperLayoutGap = stepperGap - stepperVisualEdgeInset;
  static const double stepperValueMinWidth = 30;

  /// The grey step chip inside a field's box, the height of the dial-code
  /// chip in a phone field.
  static const double stepperChipExtent = CatchSpacing.s9;

  /// How far a step chip sits from the box's edge: the same gap as above and
  /// below it.
  static const double stepperChipEdgeInset =
      (boxMinHeight - stepperChipExtent) / 2;

  /// Room beside the longest number in a stepper field, for the cursor.
  static const double stepperValueSlack = CatchSpacing.s1;
  static const double stepperValueFontSize = 15;
  static const double stepperGlyphExtent = 15;

  static const double toggleTrackWidth = CatchSpacing.s11;
  static const double toggleTrackHeight = 26;
  static const double toggleTrackInset = CatchSpacing.micro3;
  static const double toggleKnobExtent = 20;
  static const double toggleKnobOnOffset = 21;

  static const double tileRadius = CatchRadius.interactiveTile;
  static const double sectionRadius = CatchRadius.md;
  static const double sectionHeaderGap = CatchSpacing.s3;
  static const double sectionRuleGap = CatchSpacing.s2;
  static const double containedSectionFooterTopPadding = CatchSpacing.micro2;
  static const double dividedSectionFooterTopPadding = CatchSpacing.s2;
  static const double sectionCountFontSize = 12;
  static const double sectionCountLetterSpacing = 0;
  static const double sectionKickerFontSize = 13;
  static const double sectionKickerLetterSpacing = 0;

  static double get valueFontSize =>
      CatchPlatformTokens.typography.fieldValue.fontSize!;

  /// Support text under a field (`body-meta`).
  static double get captionFontSize =>
      GeneratedCatchTypeRoleTokens.bodyMeta.fontSize!;
  static double get contentBodyFontSize =>
      CatchPlatformTokens.typography.secondary.fontSize!;
  static double get chipFontSize =>
      CatchPlatformTokens.typography.control.fontSize!;
  static double get actionButtonFontSize =>
      CatchPlatformTokens.typography.control.fontSize!;
  static double get valueLineHeight =>
      CatchPlatformTokens.typography.fieldValue.height!;
  static double get multilineValueLineHeight => valueLineHeight;
  static double get contentBodyLineHeight =>
      CatchPlatformTokens.typography.secondary.height!;
  static const double contentBodyTopGap = CatchSpacing.micro3;
  static double get supportLineHeight =>
      GeneratedCatchTypeRoleTokens.bodyMeta.height!;
  static const double supportingCounterGap = CatchSpacing.s3;
  static const double errorGlyphGap = CatchSpacing.micro6;
  static double get errorGlyphExtent => captionFontSize;

  static const double spinnerExtent = CatchSpacing.s4;
  static const double actionSpinnerExtent = 13;
  static const Duration spinnerPeriod =
      GeneratedCatchMotionTokens.spinnerPeriod;

  static const double focusRingWidth = CatchStroke.focusRing;
  static const double focusRingOffset = CatchSpacing.micro2;
  static const double underlineSweepBottomOffset =
      CatchStroke.underline - CatchStroke.hairline;

  static const double activeTintAlpha =
      GeneratedCatchFieldTokens.activeTintAlpha;
  static const double pressedTintAlpha =
      GeneratedCatchFieldTokens.pressedTintAlpha;
  static const double disabledOpacity =
      GeneratedCatchFieldTokens.disabledOpacity;
  static const double boundedStepperOpacity = 0.32;
  static const double savingCancelOpacity = 0.45;
  static const double savingToggleOpacity = 0.55;
  static const double chipPressedScale = 0.97;
  static const double stepperPressedScale = 0.92;
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration standard = Duration(milliseconds: 200);
  static const Duration reveal = Duration(milliseconds: 300);
  static const Duration pressIn = Duration(milliseconds: 80);
  static const Duration pressOut = Duration(milliseconds: 180);
  static const Duration singleChoiceCloseDelay = Duration(milliseconds: 180);
  static const Duration savedStatusHold = Duration(milliseconds: 900);
  static const Duration repeatDelay = Duration(milliseconds: 400);
  static const Duration repeatNormal = Duration(milliseconds: 110);
  static const Duration repeatAccelerated = Duration(milliseconds: 55);
  static const int repeatAccelerationTicks = 10;
  static const Curve curve = Cubic(0.2, 0.7, 0.2, 1);

  static Color activeSurface(CatchTokens tokens) => Color.alphaBlend(
    tokens.ink.withValues(alpha: activeTintAlpha),
    tokens.surface,
  );

  static Color pressedSurface(CatchTokens tokens) => Color.alphaBlend(
    tokens.ink.withValues(alpha: pressedTintAlpha),
    tokens.surface,
  );
}
