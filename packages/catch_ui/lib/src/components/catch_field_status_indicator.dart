import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_field_motion.dart';
import 'package:catch_ui/src/components/catch_text_field_status.dart';
import 'package:catch_ui/src/foundations/catch_icons.dart';
import 'package:catch_ui/src/primitives/catch_loading_indicator.dart';
import 'package:material_ui/material_ui.dart';

/// How a field's save goes, at the end of its box: a spinner, then a tick.
class CatchFieldStatusIndicator extends StatefulWidget {
  const CatchFieldStatusIndicator({
    super.key,
    required this.status,
    required this.savingSemanticLabel,
    required this.savedSemanticLabel,
  });

  final CatchTextFieldStatus status;
  final String savingSemanticLabel;
  final String savedSemanticLabel;

  @override
  State<CatchFieldStatusIndicator> createState() =>
      _CatchFieldStatusIndicatorState();
}

class _CatchFieldStatusIndicatorState extends State<CatchFieldStatusIndicator> {
  late CatchTextFieldStatus _displayedStatus;
  bool _appeared = false;
  bool _appearanceScheduled = false;

  @override
  void initState() {
    super.initState();
    _displayedStatus = widget.status;
    _scheduleAppearance();
  }

  void _scheduleAppearance() {
    if (_displayedStatus == CatchTextFieldStatus.idle || _appearanceScheduled) {
      return;
    }
    _appearanceScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _appearanceScheduled = false;
      if (!mounted || _displayedStatus == CatchTextFieldStatus.idle) return;
      setState(() => _appeared = true);
    });
  }

  @override
  void didUpdateWidget(covariant CatchFieldStatusIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _displayedStatus = widget.status;
    if (oldWidget.status != widget.status) {
      _appeared = false;
      _scheduleAppearance();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final duration = catchFieldMotionDuration(context, CatchMotion.base);
    final child = switch (_displayedStatus) {
      CatchTextFieldStatus.idle => const SizedBox.shrink(
        key: ValueKey('catch-field-status-idle'),
      ),
      CatchTextFieldStatus.saving => Semantics(
        key: const ValueKey('catch-field-status-saving'),
        label: widget.savingSemanticLabel,
        child: ExcludeSemantics(
          child: AnimatedOpacity(
            key: const ValueKey('catch-field-status-entry-opacity'),
            duration: duration,
            curve: CatchMotion.standardCurve,
            opacity: _appeared ? 1 : 0,
            child: SizedBox.square(
              dimension: CatchFieldTokens.spinnerExtent,
              child: CatchLoadingIndicator.inline(color: t.ink3),
            ),
          ),
        ),
      ),
      CatchTextFieldStatus.saved => Semantics(
        key: const ValueKey('catch-field-status-saved'),
        label: widget.savedSemanticLabel,
        child: ExcludeSemantics(
          child: AnimatedOpacity(
            key: const ValueKey('catch-field-status-entry-opacity'),
            duration: duration,
            curve: CatchMotion.standardCurve,
            opacity: _appeared ? 1 : 0,
            child: AnimatedScale(
              duration: duration,
              curve: CatchMotion.easeOutBackCurve,
              scale: _appeared ? 1 : 0.85,
              child: Icon(
                CatchIcons.success,
                key: const ValueKey('catch-field-saved'),
                size: CatchFieldTokens.disclosureGlyphExtent,
                color: t.success,
              ),
            ),
          ),
        ),
      ),
    };
    return AnimatedSwitcher(
      key: const ValueKey('catch-field-status-switcher'),
      duration: duration,
      transitionBuilder: (child, animation) {
        final fade = CurvedAnimation(
          parent: animation,
          curve: CatchMotion.standardCurve,
          reverseCurve: CatchMotion.standardCurve,
        );
        final faded = FadeTransition(opacity: fade, child: child);
        if (child.key != const ValueKey('catch-field-status-saved')) {
          return faded;
        }
        final scale = Tween<double>(begin: 0.85, end: 1).animate(
          CurvedAnimation(
            parent: animation,
            curve: CatchMotion.easeOutBackCurve,
            reverseCurve: CatchMotion.standardCurve,
          ),
        );
        return ScaleTransition(scale: scale, child: faded);
      },
      child: child,
    );
  }
}
