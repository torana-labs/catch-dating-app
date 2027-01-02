import 'package:material_ui/material_ui.dart';

/// The search field of a top bar.
///
/// Passing none removes the search.
@immutable
class CatchTopBarSearch {
  const CatchTopBarSearch({
    required this.placeholder,
    this.value = '',
    this.onChanged,
  });

  final String value;
  final ValueChanged<String>? onChanged;
  final String placeholder;
}
