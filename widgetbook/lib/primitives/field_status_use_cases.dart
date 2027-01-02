import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(
  name: 'Saving and saved',
  type: CatchFieldStatusIndicator,
  path: '[Core primitives]/Fields',
)
Widget catchFieldStatusIndicatorContract(BuildContext context) {
  final status = context.knobs.object.dropdown<CatchTextFieldStatus>(
    label: 'Status',
    options: CatchTextFieldStatus.values,
    initialOption: CatchTextFieldStatus.saved,
    labelBuilder: (value) => value.name,
  );
  final disableAnimations = context.knobs.boolean(
    label: 'Disable animations',
    initialValue: false,
  );
  return MediaQuery(
    data: (MediaQuery.maybeOf(context) ?? const MediaQueryData()).copyWith(
      disableAnimations: disableAnimations,
    ),
    child: Scaffold(
      body: Center(
        child: CatchFieldStatusIndicator(
          savingSemanticLabel: context.l10n.coreCatchFieldSemanticSaving,
          savedSemanticLabel: context.l10n.coreCatchFieldSemanticSaved,
          status: status,
        ),
      ),
    ),
  );
}
