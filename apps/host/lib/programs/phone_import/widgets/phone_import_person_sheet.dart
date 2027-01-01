import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_number_row.dart';
import 'package:catch_host_app/programs/planner/program_phone.dart';
import 'package:catch_host_app/programs/planner/widgets/program_phone_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum _PersonField { name, household }

final _limits = <Object, CatchFieldLimits>{
  _PersonField.name: CatchContractConstraints
      .importProgramManifestCallablePayloadRowsItemsDisplayName
      .limits,
  _PersonField.household: CatchContractConstraints
      .importProgramManifestCallablePayloadRowsItemsHouseholdLabel
      .limits,
};

/// One picked person's details before they go on the guest list. Changes stay
/// with them as they are made. It closes with true to add them now, and with
/// false or nothing to leave them in the pile.
class PhoneImportPersonSheet extends StatefulWidget {
  const PhoneImportPersonSheet({
    super.key,
    required this.controller,
    required this.entryId,
    this.canAdd = true,
  });

  final PhoneImportController controller;
  final String entryId;

  /// False where nothing can be added, such as a preview.
  final bool canAdd;

  @override
  State<PhoneImportPersonSheet> createState() => _PhoneImportPersonSheetState();
}

class _PhoneImportPersonSheetState extends State<PhoneImportPersonSheet> {
  late PhoneImportEntry _entry = widget.controller.entry(widget.entryId)!;

  /// Why the guest list refused them. It stays in view while it is put right.
  late final _refused = _entry.issue;

  /// The whole number the phone field shows, its country code included.
  late String _phone = _shown(_entry);

  /// A number saved without its country code opens under India's, which the
  /// host sees and can change before adding.
  static String _shown(PhoneImportEntry entry) =>
      entry.phoneForImport ??
      programPhoneNumber(dialCode: '+91', typed: entry.selectedPhone ?? '');

  void _change(void Function(PhoneImportController controller) change) {
    change(widget.controller);
    setState(() => _entry = widget.controller.entry(widget.entryId) ?? _entry);
  }

  bool get _manual =>
      _entry.source == PhoneImportEntrySource.manualHouseholdMember;

  /// Whether there is a choice to make between numbers.
  bool get _several => _entry.numbers.length > 1;

  bool get _ready =>
      _entry.displayName.trim().isNotEmpty &&
      _entry.problem != PhoneImportEntryProblem.length &&
      (_manual || (_phone.isNotEmpty && programPhoneReady(_phone)));

  String _title(AppLocalizations l10n) {
    if (_manual) return l10n.phoneImportNewPerson;
    final name = _entry.originalName.trim();
    if (name.isEmpty) return l10n.phoneImportNoName;
    return _several
        ? l10n.phoneImportHasNumbers(name: name, count: _entry.numbers.length)
        : name;
  }

  void _add() {
    if (!_manual && _entry.phoneForImport != _phone) {
      widget.controller.reviewInternationalPhone(_entry.id, _phone);
    } else if (_entry.issue != null) {
      // Asked again as they are: what was refused may have been put right.
      widget.controller.rename(_entry.id, _entry.displayName);
    }
    Navigator.of(context).pop(true);
  }

  void _remove() {
    widget.controller.remove(_entry.id);
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entry = _entry;
    return CatchFormScope(
      limits: _limits,
      child: CatchSheet.sections(
        [
          if (_refused case final refused?)
            CatchNotice.inline(tone: CatchNoticeTone.warning, body: refused),
          CatchSection(
            children: [
              CatchTextField(
                key: const ValueKey<String>('phone-import-name'),
                field: _PersonField.name,
                label: l10n.phoneImportGuestName,
                mode: CatchTextFieldMode.name,
                value: entry.displayName,
                onChanged: (value) => _change((c) => c.rename(entry.id, value)),
              ),
            ],
          ),
          if (_several)
            CatchSection(
              title: l10n.phoneImportWhichNumbers,
              children: [
                for (final number in entry.numbers)
                  PhoneImportNumberRow(
                    key: ValueKey<String>('phone-import-tick-${number.value}'),
                    entry: entry,
                    number: number,
                    onTick: () {
                      _change((c) => c.tickPhone(entry.id, number.value));
                      setState(() => _phone = _shown(_entry));
                    },
                  ),
              ],
            ),
          CatchSection(
            children: [
              if (entry.selectedPhone case final selected?
                  when !_several || entry.phoneForImport == null)
                ProgramPhoneField(
                  key: ValueKey<String>('phone-import-number-$selected'),
                  inputKey: const ValueKey<String>('phone-import-number'),
                  title: l10n.phoneImportPhoneNumber,
                  initialPhone: _phone,
                  onChanged: (value) {
                    _phone = value;
                    _change((c) => c.reviewInternationalPhone(entry.id, value));
                  },
                )
              else if (!_manual && entry.numbers.isEmpty)
                CatchNotice.inline(
                  tone: CatchNoticeTone.warning,
                  body: l10n.phoneImportNoContactNumber,
                ),
              CatchTextField(
                key: const ValueKey<String>('phone-import-household'),
                field: _PersonField.household,
                label: l10n.phoneImportHousehold,
                mode: CatchTextFieldMode.name,
                optional: true,
                help: l10n.phoneImportHouseholdHelp,
                value: entry.household,
                onChanged: (value) =>
                    _change((c) => c.assignHousehold(entry.id, value)),
              ),
              CatchChoiceField<PhoneImportFamilySide>(
                key: const ValueKey<String>('phone-import-family'),
                label: l10n.phoneImportFamilySide,
                optional: true,
                value: entry.familySide == PhoneImportFamilySide.unassigned
                    ? null
                    : entry.familySide,
                options: [
                  for (final (side, label) in [
                    (PhoneImportFamilySide.partnerOne, l10n.phoneImportSideOne),
                    (PhoneImportFamilySide.partnerTwo, l10n.phoneImportSideTwo),
                    (PhoneImportFamilySide.both, l10n.phoneImportSideBoth),
                  ])
                    CatchSelectionMenuItem(value: side, label: label),
                ],
                onChanged: (side) => _change(
                  (c) => c.assignFamilySide(
                    entry.id,
                    side ?? PhoneImportFamilySide.unassigned,
                  ),
                ),
              ),
            ],
          ),
        ],
        key: const ValueKey<String>('phone-import-person-sheet'),
        title: _title(l10n),
        subtitle: _several ? l10n.phoneImportSeveralNumbers : null,
        primary: CatchDockAction(
          key: const ValueKey<String>('phone-import-person-add'),
          label: l10n.phoneImportAddToGuestList,
          onPressed: widget.canAdd && _ready ? _add : null,
        ),
        secondary: CatchDockAction(
          key: const ValueKey<String>('phone-import-remove'),
          label: l10n.phoneImportRemove,
          destructive: true,
          onPressed: _remove,
        ),
      ),
    );
  }
}
