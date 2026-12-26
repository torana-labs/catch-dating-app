import 'dart:math' as math;

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Catch settings toggle.
///
/// Matches the handoff `Toggle`: pill track, primary fill when on, quiet
/// hairline-grey track when off, and a surface knob.
class CatchToggleInput extends StatefulWidget {
  const CatchToggleInput({
    super.key,
    required this.value,
    required this.onChanged,
    this.contract,
    this.contractExemption,
    this.semanticLabel,
  }) : _field = false;

  /// Compact toggle geometry used by `CatchField.toggle`.
  ///
  /// Every Catch toggle retains one interaction and semantics implementation;
  /// only the field handoff's geometry and motion tokens differ.
  const CatchToggleInput.field({
    super.key,
    required this.value,
    required this.onChanged,
    this.contract,
    this.contractExemption,
    this.semanticLabel,
  }) : _field = true;

  final bool value;
  final ValueChanged<bool>? onChanged;
  final CatchContractFieldConstraints? contract;

  /// @public the field-contract lint reads it where the field is built.
  final String? contractExemption;
  final String? semanticLabel;
  final bool _field;

  @override
  State<CatchToggleInput> createState() => _CatchToggleInputState();
}

class _CatchToggleInputState extends State<CatchToggleInput> {
  bool _showFocusHighlight = false;

  void _activate() {
    final onChanged = widget.onChanged;
    if (onChanged != null) onChanged(!widget.value);
  }

  @override
  Widget build(BuildContext context) {
    assert(
      widget.contract == null ||
          widget.contract!.valueTypes?.contains('boolean') != false,
      'CatchToggleInput requires a boolean contract.',
    );
    final t = CatchTokens.of(context);
    final enabled = widget.onChanged != null;
    final trackColor = widget.value ? t.primary : t.line2;
    final trackWidth = widget._field
        ? CatchFieldTokens.toggleTrackWidth
        : CatchLayout.toggleTrackWidth;
    final trackHeight = widget._field
        ? CatchFieldTokens.toggleTrackHeight
        : CatchLayout.toggleTrackHeight;
    final trackInset = widget._field
        ? CatchFieldTokens.toggleTrackInset
        : CatchLayout.toggleTrackPadding;
    final knobExtent = widget._field
        ? CatchFieldTokens.toggleKnobExtent
        : CatchLayout.toggleKnobExtent;
    final disabledOpacity = widget._field
        ? CatchFieldTokens.savingToggleOpacity
        : CatchOpacity.disabledControl;
    final disableAnimations = MediaQuery.maybeOf(context)?.disableAnimations;
    final alignmentDuration = disableAnimations == true
        ? Duration.zero
        : widget._field
        ? CatchFieldTokens.standard
        : CatchMotion.fast;

    return Semantics(
      label: widget.semanticLabel,
      button: true,
      toggled: widget.value,
      enabled: enabled,
      child: FocusableActionDetector(
        enabled: enabled,
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (show) {
          if (_showFocusHighlight != show) {
            setState(() => _showFocusHighlight = show);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? _activate : null,
          child: AnimatedOpacity(
            duration: alignmentDuration,
            curve: widget._field
                ? CatchFieldTokens.curve
                : CatchMotion.standardCurve,
            opacity: enabled ? CatchOpacity.visible : disabledOpacity,
            child: SizedBox(
              key: widget._field ? const ValueKey('catch-field-toggle') : null,
              width: math.max(
                trackWidth,
                CatchPlatformTokens.minimumInteractiveExtent,
              ),
              height: CatchPlatformTokens.minimumInteractiveExtent,
              child: Center(
                child: SizedBox(
                  width: trackWidth,
                  height: trackHeight,
                  child: DecoratedBox(
                    key: widget._field
                        ? const ValueKey('catch-field-toggle-focus-outline')
                        : null,
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(CatchRadius.pill),
                      border: _showFocusHighlight
                          ? Border.all(
                              color: t.ink,
                              width: CatchFieldTokens.focusRingWidth,
                            )
                          : null,
                    ),
                    child: AnimatedContainer(
                      key: widget._field
                          ? const ValueKey('catch-field-toggle-track')
                          : null,
                      duration: alignmentDuration,
                      curve: widget._field
                          ? CatchFieldTokens.curve
                          : CatchMotion.standardCurve,
                      decoration: BoxDecoration(
                        color: trackColor,
                        borderRadius: BorderRadius.circular(CatchRadius.pill),
                      ),
                      child: AnimatedAlign(
                        duration: alignmentDuration,
                        curve: widget._field
                            ? CatchFieldTokens.curve
                            : CatchMotion.standardCurve,
                        alignment: widget.value
                            ? AlignmentDirectional.centerEnd
                            : AlignmentDirectional.centerStart,
                        child: Padding(
                          padding: EdgeInsets.all(trackInset),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(
                                CatchRadius.pill,
                              ),
                              boxShadow: CatchElevation.toggleKnob,
                            ),
                            child: SizedBox.square(dimension: knobExtent),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
