import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the organizer switcher and returns the organizer chosen, or null
/// when the sheet closed or the person chose to start another organizer,
/// which opens setup from here.
Future<String?> showHostOrganizerSwitcherSheet({
  required BuildContext context,
  required String uid,
  required List<Organizer> organizers,
  required String selectedOrganizerId,
}) async {
  final router = GoRouter.maybeOf(context);
  final choice = await showCatchBottomSheet<String>(
    context: context,
    builder: (sheetContext) => HostOrganizerSwitcherSheet(
      uid: uid,
      organizers: organizers,
      selectedOrganizerId: selectedOrganizerId,
    ),
  );
  if (choice == HostOrganizerSwitcherSheet.startAnotherValue) {
    await router?.pushNamed<void>(Routes.hostCreateOrganizerScreen.name);
    return null;
  }
  return choice;
}

/// Every organizer the account works for, each with the account's role
/// there, and under them a way to start another organizer.
class HostOrganizerSwitcherSheet extends StatelessWidget {
  const HostOrganizerSwitcherSheet({
    super.key,
    required this.uid,
    required this.organizers,
    required this.selectedOrganizerId,
  });

  /// The row value that starts another organizer instead of switching.
  static const startAnotherValue = '\u0000start-another-organizer';

  final String uid;
  final List<Organizer> organizers;
  final String selectedOrganizerId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSelectionSheet<String>(
      key: const ValueKey<String>('host-organizer-switcher-sheet'),
      title: l10n.hostsHostTodayTooltipSwitchOrganizer,
      value: selectedOrganizerId,
      items: [
        for (final organizer in organizers)
          CatchSelectionMenuItem(
            value: organizer.id,
            label: organizer.name,
            sublabel: organizer.ownerOrPrimaryHostUserId == uid
                ? l10n.hostOrganizerTeamRoleOwner
                : l10n.hostOrganizerTeamRoleHost,
          ),
      ],
      actions: [
        CatchSelectionMenuItem(
          value: startAnotherValue,
          label: l10n.hostOrganizerSwitcherStartAnother,
          icon: CatchIcons.add,
        ),
      ],
    );
  }
}
