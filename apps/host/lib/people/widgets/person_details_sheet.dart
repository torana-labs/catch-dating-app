import 'dart:async';

import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_host_app/people/add_person_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Changes a person's details: the name the team sees and, while they are
/// not matched to an account, their number and email. It stays open while
/// [onSave] runs and pops true once that worked.
class HostPersonDetailsSheet extends StatefulWidget {
  const HostPersonDetailsSheet({
    super.key,
    required this.detail,
    required this.onSave,
    this.contacts = true,
  });

  final HostAudienceContactDetail detail;

  /// Whether this host sees phone numbers and emails.
  final bool contacts;

  /// Saves what was typed; false when it did not work.
  final Future<bool> Function(HostAddPersonDraft draft) onSave;

  @override
  State<HostPersonDetailsSheet> createState() => _HostPersonDetailsSheetState();
}

class _HostPersonDetailsSheetState extends State<HostPersonDetailsSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.detail.displayName);
  late final _phone = TextEditingController(text: widget.detail.phoneE164);
  late final _email = TextEditingController(text: widget.detail.email);
  bool _saving = false;
  bool _contactMethodMissing = false;

  /// The server also refuses people who came from an import or a form. The
  /// page does not know where a person came from, so the sheet says so.
  bool get _contactEditable =>
      widget.contacts &&
      !widget.detail.linkedAccount &&
      widget.detail.identityState == HostAudienceIdentityState.unlinked;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  void _contactMethodChanged(String _) {
    if (_contactMethodMissing) setState(() => _contactMethodMissing = false);
  }

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    final detail = widget.detail;
    final typed = HostAddPersonDraft.typed(
      name: _name.text,
      phone: _phone.text,
      email: _email.text,
      note: '',
    );
    // What the host left alone goes back exactly as it was stored.
    final draft = HostAddPersonDraft(
      name: typed.name,
      phone: _phone.text == (detail.phoneE164 ?? '')
          ? detail.phoneE164
          : typed.phone,
      email: _email.text == (detail.email ?? '') ? detail.email : typed.email,
      note: null,
    );
    final contactChanged =
        draft.phone != detail.phoneE164 || draft.email != detail.email;
    if (contactChanged && !draft.hasContactMethod) {
      setState(() => _contactMethodMissing = true);
      return;
    }
    if (contactChanged || draft.name != detail.displayName) {
      setState(() => _saving = true);
      // provider-graph: ownership-widget-async-callback:_HostPersonDetailsSheetState._save:await:widget.onSave watch CAT156 -- The page runs the write as a mutation and shows its error; the sheet holds only its busy flag and what was typed.
      final saved = await widget.onSave(draft);
      if (!mounted) return;
      setState(() => _saving = false);
      // Closed by hand meanwhile: a pop would take the page under it.
      if (!saved || ModalRoute.isCurrentOf(context) != true) return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final states = <WidgetState>{if (_saving) WidgetState.disabled};
    return CatchSheet.standard(
      title: context.l10n.hostPeopleChangeDetails,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-person-details-save'),
        label: l10n.hostOrganizerPageSave,
        role: CatchButtonEmphasis.commit,
        status: _saving ? CatchButtonStatus.loading : CatchButtonStatus.idle,
        onPressed: _saving ? null : () => unawaited(_save()),
      ),
      child: Form(
        key: _formKey,
        child: CatchSection(
          dividers: CatchSectionPlacement.none,
          children: [
            CatchField.input(
              key: const ValueKey<String>('host-person-details-name'),
              copy: copy,
              title: l10n.hostCustomersName,
              contract: CatchContractConstraints
                  .createOrganizerContactCallablePayloadDisplayName,
              controller: _name,
              textCapitalization: TextCapitalization.words,
              states: states,
              onValidate: (value) => (value ?? '').trim().isEmpty
                  ? l10n.hostCustomersNameRequired
                  : null,
            ),
            if (_contactEditable) ...[
              CatchField.input(
                key: const ValueKey<String>('host-person-details-phone'),
                copy: copy,
                title: l10n.hostCustomersPhone,
                contract: CatchContractConstraints
                    .createOrganizerContactCallablePayloadPhoneE164,
                controller: _phone,
                labelMode: CatchFieldLabelTextMode.optional,
                keyboardType: TextInputType.phone,
                states: states,
                onValidate: (value) =>
                    value == (widget.detail.phoneE164 ?? '') ||
                        hostAddPersonPhoneValid(value ?? '')
                    ? null
                    : l10n.hostCustomersPhoneInvalid,
                onChanged: _contactMethodChanged,
              ),
              CatchField.input(
                key: const ValueKey<String>('host-person-details-email'),
                copy: copy,
                title: l10n.hostCustomersEmail,
                contract: CatchContractConstraints
                    .createOrganizerContactCallablePayloadEmail,
                controller: _email,
                labelMode: CatchFieldLabelTextMode.optional,
                keyboardType: TextInputType.emailAddress,
                states: states,
                onValidate: (value) =>
                    value == (widget.detail.email ?? '') ||
                        hostAddPersonEmailValid(value ?? '')
                    ? null
                    : l10n.hostCustomersEmailInvalid,
                onChanged: _contactMethodChanged,
              ),
              CatchText(
                l10n.hostPeopleContactDetailsHelp,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              if (_contactMethodMissing)
                CatchNotice.inline(
                  tone: CatchNoticeTone.danger,
                  body: l10n.hostCustomersContactMethodRequired,
                ),
            ],
          ],
        ),
      ),
    );
  }
}
