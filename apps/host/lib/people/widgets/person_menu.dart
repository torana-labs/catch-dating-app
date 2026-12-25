import 'dart:async';

import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_host_app/people/pending_copy.dart';
import 'package:catch_host_app/people/person_actions.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The person menu's actions.
enum HostPersonMenuAction { addNote, logCall, changeDetails, remove }

/// The three-dot menu on a person: add a note, log a call, change their
/// details and remove them. The server takes each from the organizer's
/// managers, who are also the only ones who can read [detail]; without it
/// nothing can be picked.
class HostPersonMenu extends StatefulWidget {
  const HostPersonMenu({
    super.key,
    required this.detail,
    required this.removing,
    required this.onRemoved,
  });

  final HostAudienceContactDetail? detail;

  /// A removal is saving; nothing else can start.
  final bool removing;

  /// The person is gone from People: leave their page.
  final VoidCallback onRemoved;

  @override
  State<HostPersonMenu> createState() => _HostPersonMenuState();
}

class _HostPersonMenuState extends State<HostPersonMenu> {
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detail = widget.detail;
    final ready = detail != null && !widget.removing;
    return CatchMenu<HostPersonMenuAction>.anchored(
      controller: _menu,
      items: [
        CatchMenuItem(
          value: HostPersonMenuAction.addNote,
          label: l10n.hostPeopleAddNote,
          icon: CatchIcons.note,
          enabled: ready,
        ),
        CatchMenuItem(
          value: HostPersonMenuAction.logCall,
          label: PendingHostCopy.hostPeopleLogCall,
          icon: CatchIcons.phone,
          enabled: ready,
        ),
        CatchMenuItem(
          value: HostPersonMenuAction.changeDetails,
          label: PendingHostCopy.hostPeopleChangeDetails,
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
        // The menu stays open on its own, over whatever opens next.
        _menu.close();
        if (detail == null) return;
        unawaited(switch (action) {
          HostPersonMenuAction.addNote => addHostPersonNote(context, detail),
          HostPersonMenuAction.logCall => logHostPersonCall(context, detail),
          HostPersonMenuAction.changeDetails => changeHostPersonDetails(
            context,
            detail,
          ),
          HostPersonMenuAction.remove => removeHostPerson(
            context,
            detail,
            onRemoved: widget.onRemoved,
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
