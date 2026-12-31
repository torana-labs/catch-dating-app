import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_host_app/programs/phone_import/widgets/phone_import_number_row.dart';
import 'package:catch_host_app/programs/planner/program_phone.dart';
import 'package:catch_host_app/programs/planner/widgets/program_phone_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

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
  late final _name = TextEditingController(text: _entry.displayName);
  late final _household = TextEditingController(text: _entry.household);

  /// The whole number the phone field shows, its country code included.
  late String _phone = _shown(_entry);

  @override
  void dispose() {
    _name.dispose();
    _household.dispose();
    super.dispose();
  }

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
    final copy = catchFieldCopy(l10n);
    final entry = _entry;
    return CatchSheet.standard(
      key: const ValueKey<String>('phone-import-person-sheet'),
      title: _title(l10n),
      subtitle: _several ? l10n.phoneImportSeveralNumbers : null,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('phone-import-person-add'),
        label: l10n.phoneImportAddToGuestList,
        role: CatchButtonEmphasis.commit,
        onPressed: widget.canAdd && _ready ? _add : null,
      ),
      child: CatchStack(
        children: [
          if (entry.issue case final issue?)
            CatchNotice.inline(tone: CatchNoticeTone.warning, body: issue),
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchField.input(
                key: const ValueKey<String>('phone-import-name'),
                copy: copy,
                title: l10n.phoneImportGuestName,
                controller: _name,
                contractExemption:
                    'Goes out as importProgramManifest.displayName; nothing is written before the host adds them.',
                textCapitalization: TextCapitalization.words,
                onChanged: (value) => _change((c) => c.rename(entry.id, value)),
              ),
              if (_manual)
                CatchField.read(
                  copy: copy,
                  title: l10n.phoneImportPhoneNumber,
                  body: l10n.phoneImportNoPhoneNeeded,
                  bodyMaxLines: 3,
                ),
              if (_several)
                CatchSection(
                  title: l10n.phoneImportWhichNumbers,
                  dividers: CatchSectionPlacement.none,
                  children: [
                    for (final number in entry.numbers)
                      PhoneImportNumberRow(
                        key: ValueKey<String>(
                          'phone-import-tick-${number.value}',
                        ),
                        entry: entry,
                        number: number,
                        onTick: () {
                          _change((c) => c.tickPhone(entry.id, number.value));
                          setState(() => _phone = _shown(_entry));
                        },
                      ),
                  ],
                ),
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
              CatchField.input(
                key: const ValueKey<String>('phone-import-household'),
                copy: copy,
                title: l10n.phoneImportHousehold,
                inputHint: l10n.phoneImportHousehold,
                controller: _household,
                contractExemption:
                    'Goes out as importProgramManifest.householdLabel; nothing is written before the host adds them.',
                labelMode: CatchFieldLabelTextMode.hiddenOptional,
                helperText:
                    '${copy.label.optionalLabel} · ${l10n.phoneImportHouseholdHelp}',
                onChanged: (value) =>
                    _change((c) => c.assignHousehold(entry.id, value)),
              ),
              CatchField<PhoneImportFamilySide>.select(
                key: const ValueKey<String>('phone-import-family'),
                copy: copy,
                title: l10n.phoneImportFamilySide,
                contractExemption:
                    'Goes out as importProgramManifest.groupLabels; nothing is written before the host adds them.',
                values: PhoneImportFamilySide.values,
                itemLabelBuilder: (side) => switch (side) {
                  PhoneImportFamilySide.unassigned => l10n.phoneImportSideNone,
                  PhoneImportFamilySide.partnerOne => l10n.phoneImportSideOne,
                  PhoneImportFamilySide.partnerTwo => l10n.phoneImportSideTwo,
                  PhoneImportFamilySide.both => l10n.phoneImportSideBoth,
                },
                value: entry.familySide,
                onChanged: (side) {
                  if (side == null) return;
                  _change((c) => c.assignFamilySide(entry.id, side));
                },
              ),
            ],
          ),
          CatchButton.text(
            key: const ValueKey<String>('phone-import-remove'),
            label: l10n.phoneImportRemove,
            tone: CatchButtonTone.danger,
            onPressed: _remove,
          ),
        ],
      ),
    );
  }
}
