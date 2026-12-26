import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Shared accordion and save contract',
  type: CatchFormRowScope,
  path: '[Core patterns]/Form rows',
)
Widget formRowScopeStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'Form row scope',
  catalogId: 'catch.field',
  children: [
    for (final mode in CatchFormListMode.values)
      _FormRowScopeFields(mode: mode),
  ],
);

class _FormRowScopeFields extends StatefulWidget {
  const _FormRowScopeFields({required this.mode});

  final CatchFormListMode mode;

  @override
  State<_FormRowScopeFields> createState() => _FormRowScopeFieldsState();
}

class _FormRowScopeFieldsState extends State<_FormRowScopeFields> {
  final _accordion = CatchAccordionController(initialExpanded: 'name');
  String _name = 'Alex';
  String _city = 'Mumbai';

  @override
  void dispose() {
    _accordion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CatchFormList<(String, String)>(
    fieldCopy: catchFieldCopy(context.l10n),
    title: widget.mode == CatchFormListMode.explicit
        ? 'Explicit confirmation'
        : 'Save on blur',
    accordion: _accordion,
    textCommitMode: widget.mode,
    rows: [
      CatchFormTextRow<(String, String)>(
        id: 'name',
        icon: CatchIcons.person,
        label: 'Name',
        currentValue: _name,
        validationCopy: catchFormValidationCopy(context.l10n),
        patchForValue: (value) => ('name', value as String),
      ),
      CatchFormTextRow<(String, String)>(
        id: 'city',
        icon: CatchIcons.location,
        label: 'City',
        currentValue: _city,
        validationCopy: catchFormValidationCopy(context.l10n),
        patchForValue: (value) => ('city', value as String),
      ),
    ],
    onSave: (patch) async {
      setState(() {
        if (patch.$1 == 'name') {
          _name = patch.$2;
        } else {
          _city = patch.$2;
        }
      });
      return true;
    },
    errorTextBuilder: (_, error) => error.toString(),
  );
}
