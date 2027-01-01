import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:catch_ui/src/foundations/catch_row_part.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoSwitch;
import 'package:material_ui/material_ui.dart';

/// Turns one setting on or off, at once.
///
/// It is the phone's own switch in the Catch colors: the iPhone's on Apple
/// devices and Android's everywhere else. So it can be dragged, it ticks, and
/// it follows the phone's settings for motion and on and off labels. There is
/// one size, and no screen or field draws another.
class CatchToggleInput extends StatelessWidget implements CatchRowControl {
  const CatchToggleInput({
    super.key,
    required this.value,
    required this.onChanged,
    this.contract,
    this.contractExemption,
    this.semanticLabel,
  });

  final bool value;

  /// Null while the setting cannot change.
  final ValueChanged<bool>? onChanged;
  final CatchContractFieldConstraints? contract;

  /// @public the field-contract lint reads it where the field is built.
  final String? contractExemption;
  final String? semanticLabel;

  /// The iPhone's switch keeps this much clear space at each side of its
  /// track, which would pull the track in from the end of its row.
  static const double _appleSideSpace = CatchSpacing.s1;
  static const double _appleTrackWidth = 51;

  @override
  Widget build(BuildContext context) {
    assert(
      contract == null || contract!.valueTypes?.contains('boolean') != false,
      'CatchToggleInput requires a boolean contract.',
    );
    final t = CatchTokens.of(context);
    final apple = CatchPlatformTokens.usesAppleMetrics;
    final onChanged = this.onChanged;
    // The iPhone's switch ticks by itself.
    void change(bool next) {
      catchSelectionHaptic();
      onChanged!(next);
    }

    return Semantics(
      container: true,
      label: semanticLabel,
      child: GestureDetector(
        // The switch is shorter than a finger's target; this fills the rest.
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onChanged == null ? null : () => change(!value),
        child: SizedBox(
          width: apple ? _appleTrackWidth : GeneratedCatchSizeTokens.switchW,
          height: CatchPlatformTokens.minimumInteractiveExtent,
          child: apple
              ? OverflowBox(
                  maxWidth: _appleTrackWidth + _appleSideSpace * 2,
                  child: CupertinoSwitch(
                    value: value,
                    onChanged: onChanged,
                    activeTrackColor: t.primary,
                    inactiveTrackColor: t.switchOff,
                    thumbColor: t.onPrimary,
                    inactiveThumbColor: CatchTokens.editorialWhite,
                    focusColor: t.focus,
                  ),
                )
              : Opacity(
                  opacity: onChanged == null
                      ? CatchOpacity.disabledControl
                      : CatchOpacity.visible,
                  // Android's paints on a Material, which not every page is.
                  child: Material(
                    type: MaterialType.transparency,
                    child: Switch(
                      value: value,
                      onChanged: onChanged == null ? null : change,
                      padding: EdgeInsets.zero,
                      // Off, it is an outline around a smaller, darker dot.
                      thumbColor: _onOff(t.onPrimary, t.ink3),
                      trackColor: _onOff(t.primary, t.switchOff),
                      trackOutlineColor: _onOff(Colors.transparent, t.ink3),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  static WidgetStateProperty<Color> _onOff(Color on, Color off) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? on : off,
      );
}
