import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:catch_ui/src/components/catch_search_field_copy.dart';
import 'package:material_ui/material_ui.dart';

/// The search field of a top bar.
///
/// Copy and interaction text are required so a top bar cannot silently fall
/// back to English. Passing no config removes the search affordance.
@immutable
class CatchTopBarSearch {
  const CatchTopBarSearch({
    required this.copy,
    required this.placeholder,
    this.value = '',
    this.contract,
    this.onChanged,
  });

  final CatchSearchFieldCopy copy;
  final String value;
  final CatchContractFieldConstraints? contract;
  final ValueChanged<String>? onChanged;
  final String placeholder;
}
