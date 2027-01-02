import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A field on a page without a Save button: what is typed is saved once the
/// field is left. A value with a [problem] stays in its box with the reason,
/// and nothing is sent.
class SavedWhenLeft<T> extends StatefulWidget with CatchOutlinedField {
  const SavedWhenLeft({
    super.key,
    required this.value,
    required this.onSave,
    required this.builder,
    this.problem,
  });

  /// What is saved now.
  final T value;

  /// Null locks the field.
  final ValueChanged<T>? onSave;

  /// What is wrong with a typed value, in words; null when it may be saved.
  final String? Function(T typed)? problem;

  /// The field itself: what it holds, its `onChanged` and its error.
  final Widget Function(T typed, ValueChanged<T>? onChanged, String? error)
  builder;

  @override
  State<SavedWhenLeft<T>> createState() => _SavedWhenLeftState<T>();
}

class _SavedWhenLeftState<T> extends State<SavedWhenLeft<T>> {
  late T _typed = widget.value;
  bool _left = false;

  @override
  void didUpdateWidget(SavedWhenLeft<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _typed = widget.value;
  }

  String? get _problem => widget.problem?.call(_typed);

  void _onFocus(bool focused) {
    setState(() => _left = !focused);
    if (focused || _typed == widget.value || _problem != null) return;
    widget.onSave?.call(_typed);
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: _onFocus,
    child: widget.builder(
      _typed,
      widget.onSave == null ? null : (typed) => setState(() => _typed = typed),
      _left ? _problem : null,
    ),
  );
}
