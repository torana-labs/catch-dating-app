import 'package:catch_tokens/catch_tokens.dart';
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
    this.semanticLabel,
  });

  /// Null while it is not known. The switch then leaves its place empty: it
  /// never shows an answer nobody gave, and nothing moves when it comes.
  final bool? value;

  /// Null while the setting cannot change.
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  /// The iPhone's switch keeps this much clear space at each side of its
  /// track, which would pull the track in from the end of its row.
  static const double _appleSideSpace = CatchSpacing.s1;
  static const double _appleTrackWidth = CatchLayout.appleSwitchTrackWidth;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final apple = CatchPlatformTokens.usesAppleMetrics;
    final width = apple ? _appleTrackWidth : GeneratedCatchSizeTokens.switchW;
    final height = CatchPlatformTokens.minimumInteractiveExtent;
    final value = this.value;
    if (value == null) return SizedBox(width: width, height: height);
    final onChanged = this.onChanged;
    // The iPhone's switch ticks by itself.
    void change(bool next) {
      catchSelectionHaptic();
      onChanged!(next);
    }

    // A switch that is on keeps its look when it can't be changed.
    final stays = value && onChanged == null;
    return Semantics(
      container: true,
      label: semanticLabel,
      child: GestureDetector(
        // The switch is shorter than a finger's target; this fills the rest.
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onChanged == null ? null : () => change(!value),
        child: SizedBox(
          width: width,
          height: height,
          child: apple
              ? OverflowBox(
                  maxWidth: _appleTrackWidth + _appleSideSpace * 2,
                  // The iPhone's switch fades by itself when it takes no
                  // change, so this one takes it and is never reached.
                  child: Semantics(
                    enabled: stays ? false : null,
                    toggled: stays ? true : null,
                    excludeSemantics: stays,
                    child: IgnorePointer(
                      ignoring: stays,
                      child: ExcludeFocus(
                        excluding: stays,
                        child: CupertinoSwitch(
                          value: value,
                          onChanged: stays ? (_) {} : onChanged,
                          activeTrackColor: t.primary,
                          inactiveTrackColor: t.switchOff,
                          thumbColor: t.onPrimary,
                          inactiveThumbColor: CatchTokens.editorialWhite,
                          focusColor: t.focus,
                        ),
                      ),
                    ),
                  ),
                )
              : Opacity(
                  opacity: onChanged == null && !stays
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
