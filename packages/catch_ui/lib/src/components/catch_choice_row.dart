import 'package:catch_ui/src/components/catch_contract_field_constraints.dart';
import 'package:catch_ui/src/components/catch_index_row.dart';
import 'package:catch_ui/src/components/catch_row_end.dart';
import 'package:catch_ui/src/foundations/catch_transitions.dart';
import 'package:flutter/widgets.dart';

/// One answer to a question that takes one answer, as a row that ends in a
/// ring. The answers stand together in one [CatchSection], whose title is the
/// question.
///
/// What is chosen never fades, so a locked question still shows its answer.
/// The section's footer says why it is locked.
///
/// A question with a long list of answers opens a picker instead. Chips are for
/// filtering a list and for picking several things, never for one answer.
///
/// [CatchSection]: CatchSection
class CatchChoiceRow extends StatelessWidget {
  const CatchChoiceRow({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.support,
    this.icon,
    this.contract,
    this.contractValue,
    this.contractExemption,
  });

  final String title;
  final bool selected;

  /// Null while this answer cannot be chosen. It then fades, unless it is the
  /// one that holds.
  final VoidCallback? onTap;

  /// What choosing it means. It wraps and is never cut.
  final String? support;

  /// Every answer of a question has an icon, or none has.
  final IconData? icon;

  /// The stored field the question sets, for the form contract inventory.
  final CatchContractFieldConstraints? contract;

  /// This answer as the field stores it.
  final String? contractValue;

  /// @public why the answer changes no stored field; the form contract
  /// inventory reads it where the row is built.
  final String? contractExemption;

  @override
  Widget build(BuildContext context) {
    final allowed = contract?.enumValues;
    assert(
      contractValue == null ||
          allowed == null ||
          allowed.contains(contractValue),
      'CatchChoiceRow value must be allowed by its contract.',
    );
    final onTap = this.onTap;
    return CatchIndexRow(
      title: title,
      meta: support,
      icon: icon,
      end: CatchRowEnd.ring(chosen: selected),
      onTap: onTap == null
          ? null
          : () {
              if (!selected) catchSelectionHaptic();
              onTap();
            },
    );
  }
}
