import 'package:catch_host_app/people/add_person_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Add person: the name the team sees, a mobile number or an email (at least
/// one), and an optional private note. Adding someone does not grant
/// permission to message them, and the form says so.
class HostAddPersonBody extends StatelessWidget {
  const HostAddPersonBody({
    super.key,
    required this.draft,
    required this.onDraft,
    this.checked = false,
  });

  final HostPersonDraft draft;

  final ValueChanged<HostPersonDraft> onDraft;

  /// Add was pressed, so what is missing or wrong says so.
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchFormScope(
      limits: hostPersonLimits,
      child: CatchPageBody.sections(lane: CatchPageBodySize.reading, [
        CatchTextField(
          key: const ValueKey<String>('host-add-customer-name'),
          field: HostPersonField.name,
          label: l10n.hostCustomersName,
          mode: CatchTextFieldMode.name,
          value: draft.name,
          onChanged: (name) => onDraft(draft.copyWith(name: name)),
          error: checked && !draft.nameReady
              ? l10n.hostCustomersNameRequired
              : null,
        ),
        CatchSection(
          title: l10n.hostAudienceContactMethod,
          footer: CatchText(
            l10n.hostAudienceAddedContactPermission,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          children: [
            PhoneNumberField(
              // No contract: a phone field knows its country's length itself.
              key: const ValueKey<String>('host-add-customer-phone'),
              label: l10n.hostCustomersPhone,
              // One of the two is needed, so neither calls itself optional.
              help: l10n.hostAudienceContactRequirement,
              value: draft.phone,
              onChanged: (phone) => onDraft(draft.copyWith(phone: phone)),
              error: !checked
                  ? null
                  : !draft.phoneReady
                  ? l10n.hostCustomersPhoneInvalid
                  : !draft.reachable
                  ? l10n.hostCustomersContactMethodRequired
                  : null,
            ),
            CatchTextField(
              key: const ValueKey<String>('host-add-customer-email'),
              field: HostPersonField.email,
              label: l10n.hostCustomersEmail,
              mode: CatchTextFieldMode.email,
              value: draft.email,
              onChanged: (email) => onDraft(draft.copyWith(email: email)),
              error: checked && !draft.emailReady
                  ? l10n.hostCustomersEmailInvalid
                  : null,
            ),
          ],
        ),
        CatchTextField.paragraph(
          key: const ValueKey<String>('host-add-customer-note'),
          field: HostPersonField.note,
          label: l10n.hostCustomersInitialNote,
          help: l10n.hostCustomersInitialNoteHelp,
          optional: true,
          value: draft.note,
          onChanged: (note) => onDraft(draft.copyWith(note: note)),
        ),
      ]),
    );
  }
}
