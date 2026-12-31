import 'dart:async';

import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_host_app/people/person_actions.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The person menu's actions.
enum HostPersonMenuAction {
  addNote,
  logCall,
  whatsappByHand,
  changeDetails,
  remove,
}

/// The three-dot menu on a person: add a note, log a call, write to them from
/// the host's own WhatsApp, change their details and remove them. The server takes each from the organizer's
/// managers, who are also the only ones who can read [detail]; without it
/// nothing can be picked.
class HostPersonMenu extends StatelessWidget {
  const HostPersonMenu({
    super.key,
    required this.detail,
    required this.removing,
    required this.onRemoved,
    this.contacts = true,
  });

  final HostAudienceContactDetail? detail;

  /// A removal is saving; nothing else can start.
  final bool removing;

  /// The person is gone from People: leave their page.
  final VoidCallback onRemoved;

  /// Whether this host sees phone numbers and emails, and so can change them.
  final bool contacts;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detail = this.detail;
    final ready = detail != null && !removing;
    return CatchMenu<HostPersonMenuAction>.anchored(
      items: [
        CatchMenuItem(
          value: HostPersonMenuAction.addNote,
          label: l10n.hostPeopleAddNote,
          icon: CatchIcons.note,
          enabled: ready,
        ),
        CatchMenuItem(
          value: HostPersonMenuAction.logCall,
          label: context.l10n.hostPeopleLogCall,
          icon: CatchIcons.phone,
          enabled: ready,
        ),
        if (detail == null || hostPersonWhatsappNumber(detail) != null)
          CatchMenuItem(
            value: HostPersonMenuAction.whatsappByHand,
            label: context.l10n.hostPeopleWhatsappByHand,
            icon: CatchIcons.chat,
            enabled: ready,
          ),
        CatchMenuItem(
          value: HostPersonMenuAction.changeDetails,
          label: context.l10n.hostPeopleChangeDetails,
          icon: CatchIcons.edit,
          enabled: ready,
        ),
        CatchMenuItem(
          value: HostPersonMenuAction.remove,
          label: l10n.hostOrganizerTeamRemove,
          icon: CatchIcons.personRemoved,
          danger: true,
          enabled: ready,
        ),
      ],
      onSelected: (action, _) {
        if (detail == null) return;
        unawaited(switch (action) {
          HostPersonMenuAction.addNote => addHostPersonNote(context, detail),
          HostPersonMenuAction.logCall => logHostPersonCall(context, detail),
          HostPersonMenuAction.whatsappByHand => whatsappHostPersonByHand(
            context,
            detail,
          ),
          HostPersonMenuAction.changeDetails => changeHostPersonDetails(
            context,
            detail,
            contacts: contacts,
          ),
          HostPersonMenuAction.remove => removeHostPerson(
            context,
            detail,
            onRemoved: onRemoved,
          ),
        });
      },
      builder: (context, controller, _) => CatchIconAction.toolbar(
        icon: CatchIcons.more,
        tooltip: l10n.hostPeopleMoreActions,
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}
