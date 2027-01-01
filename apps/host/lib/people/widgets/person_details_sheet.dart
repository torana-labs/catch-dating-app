import 'dart:async';

import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_host_app/people/add_person_state.dart';
import 'package:catch_host_app/people/people_sheet_saving.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A person's details as the host leaves them, in the shape they are stored.
typedef HostPersonDetails = ({String name, String? phone, String? email});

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

  /// Saves what was typed; what it throws shows over the button.
  final Future<void> Function(HostPersonDetails details) onSave;

  @override
  State<HostPersonDetailsSheet> createState() => _HostPersonDetailsSheetState();
}

class _HostPersonDetailsSheetState extends State<HostPersonDetailsSheet>
    with HostPeopleSheetSaving {
  late final _stored = HostPersonDraft.of(
    name: widget.detail.displayName,
    phone: widget.detail.phoneE164,
    email: widget.detail.email,
  );
  late var _draft = _stored;

  /// Save was pressed, so what is wrong says so.
  bool _checked = false;

  /// The server also refuses people who came from an import or a form. The
  /// page does not know where a person came from, so the sheet says so.
  bool get _contactEditable =>
      widget.contacts &&
      !widget.detail.linkedAccount &&
      widget.detail.identityState == HostAudienceIdentityState.unlinked;

  // What the host left alone goes back exactly as it was stored.
  bool get _samePhone => _draft.phone == _stored.phone;
  bool get _sameEmail => _draft.email == _stored.email;
  HostPersonDetails get _details => (
    name: _draft.sentName,
    phone: _samePhone ? widget.detail.phoneE164 : _draft.sentPhone,
    email: _sameEmail ? widget.detail.email : _draft.sentEmail,
  );

  bool get _phoneWrong => !_samePhone && !_draft.phoneReady;
  bool get _emailWrong => !_sameEmail && !_draft.emailReady;
  bool get _unreachable =>
      !(_samePhone && _sameEmail) &&
      _details.phone == null &&
      _details.email == null;

  void _edit(HostPersonDraft draft) => setState(() => _draft = draft);

  void _save() {
    setState(() => _checked = true);
    if (!_draft.nameReady || _phoneWrong || _emailWrong || _unreachable) return;
    final detail = widget.detail;
    final details = _details;
    if (details ==
        (
          name: detail.displayName,
          phone: detail.phoneE164,
          email: detail.email,
        )) {
      return Navigator.of(context).pop(true);
    }
    unawaited(save(() => widget.onSave(details), result: (_) => true));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchFormScope(
      limits: hostPersonLimits,
      child: CatchSheet.sections(
        [
          CatchSection(
            footer: _contactEditable
                ? CatchText(
                    l10n.hostPeopleContactDetailsHelp,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  )
                : null,
            children: [
              CatchTextField(
                key: const ValueKey<String>('host-person-details-name'),
                field: HostPersonField.name,
                label: l10n.hostCustomersName,
                mode: CatchTextFieldMode.name,
                value: _draft.name,
                onChanged: (name) => _edit(_draft.copyWith(name: name)),
                error: _checked && !_draft.nameReady
                    ? l10n.hostCustomersNameRequired
                    : null,
              ),
              if (_contactEditable) ...[
                PhoneNumberField(
                  // No contract: a phone field knows its country's length itself.
                  key: const ValueKey<String>('host-person-details-phone'),
                  label: l10n.hostCustomersPhone,
                  optional: true,
                  value: _draft.phone,
                  onChanged: (phone) => _edit(_draft.copyWith(phone: phone)),
                  error: _checked && _phoneWrong
                      ? l10n.hostCustomersPhoneInvalid
                      : null,
                ),
                CatchTextField(
                  key: const ValueKey<String>('host-person-details-email'),
                  field: HostPersonField.email,
                  label: l10n.hostCustomersEmail,
                  mode: CatchTextFieldMode.email,
                  optional: true,
                  value: _draft.email,
                  onChanged: (email) => _edit(_draft.copyWith(email: email)),
                  error: _checked && _emailWrong
                      ? l10n.hostCustomersEmailInvalid
                      : null,
                ),
              ],
            ],
          ),
        ],
        title: l10n.hostPeopleChangeDetails,
        error: _checked && _unreachable
            ? l10n.hostCustomersContactMethodRequired
            : saveError,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-person-details-save'),
          label: l10n.hostOrganizerPageSave,
          loading: saving,
          onPressed: _save,
        ),
      ),
    );
  }
}
