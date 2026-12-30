import 'package:catch_host_app/organizer/team/permission_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The eight switches in their groups, with the quick picks over them, as
/// both the invite and a host's own screen show them.
List<Widget> organizerAccessSections(
  BuildContext context, {
  required Set<OrganizerPermission> can,
  required ValueChanged<Set<OrganizerPermission>>? onChanged,
}) {
  final l10n = context.l10n;
  final picks = [
    (l10n.hostOrganizerAccessPickDoor, OrganizerPermission.doorPick),
    (l10n.hostOrganizerAccessPickEvents, OrganizerPermission.eventsPick),
    (l10n.hostOrganizerAccessPickEverything, OrganizerPermission.everything),
  ];
  return [
    CatchSection(
      title: l10n.hostOrganizerAccessPicks,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          wrap: true,
          children: [
            for (final (label, pick) in picks)
              CatchChip.choice(
                key: ValueKey<String>('access-pick-$label'),
                label: label,
                selected: setEquals(can, pick),
                mode: CatchChipMode.single,
                onPressed: onChanged == null ? null : () => onChanged(pick),
              ),
          ],
        ),
      ],
    ),
    OrganizerAccessSection(
      title: l10n.hostOrganizerAccessEventsGroup,
      permissions: const [
        OrganizerPermission.events,
        OrganizerPermission.door,
        OrganizerPermission.page,
      ],
      on: can,
      detailOf: (permission) => permission.switchDetail(l10n),
      onChanged: onChanged,
    ),
    OrganizerAccessSection(
      title: l10n.hostOrganizerAccessGuestsGroup,
      permissions: const [
        OrganizerPermission.guests,
        OrganizerPermission.contacts,
        OrganizerPermission.messages,
      ],
      on: can,
      detailOf: (permission) => permission.switchDetail(l10n),
      onChanged: onChanged,
    ),
    OrganizerAccessSection(
      title: l10n.hostOrganizerAccessMoneyGroup,
      permissions: const [OrganizerPermission.sales, OrganizerPermission.money],
      on: can,
      detailOf: (permission) => permission.switchDetail(l10n),
      onChanged: onChanged,
    ),
  ];
}

/// One group of switches, a row each.
class OrganizerAccessSection extends StatelessWidget {
  const OrganizerAccessSection({
    super.key,
    required this.title,
    required this.permissions,
    required this.on,
    required this.detailOf,
    required this.onChanged,
  });

  final String title;
  final List<OrganizerPermission> permissions;
  final Set<OrganizerPermission> on;
  final String Function(OrganizerPermission) detailOf;

  /// Gets everything that is on after a switch moves; null while saving.
  final ValueChanged<Set<OrganizerPermission>>? onChanged;

  void _set(OrganizerPermission permission, bool value) =>
      onChanged?.call(OrganizerPermission.toggled(on, permission, on: value));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final permissions = CatchFilled.of(this.permissions);
    if (permissions == null) return const SizedBox.shrink();
    return CatchSection(
      title: title,
      children: [
        for (final permission in permissions)
          CatchIndexRow(
            key: ValueKey<String>('access-${permission.name}'),
            title: permission.switchName(l10n),
            titleMaxLines: 3,
            subtitle: detailOf(permission),
            onTap: onChanged == null
                ? null
                : () => _set(permission, !on.contains(permission)),
            end: CatchRowEnd.control(
              CatchToggleInput(
                semanticLabel: permission.switchName(l10n),
                contractExemption:
                    'One name in the permissions list; the list is the field.',
                value: on.contains(permission),
                onChanged: onChanged == null
                    ? null
                    : (value) => _set(permission, value),
              ),
            ),
          ),
      ],
    );
  }
}

/// What the owner alone can do, under the switches.
class OrganizerAccessText extends StatelessWidget {
  const OrganizerAccessText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => CatchText(
    text,
    variant: CatchTextVariant.bodySmall,
    tone: CatchTextTone.secondary,
  );
}

/// Asks before a host may change where guests' money goes. True when nothing
/// needs asking, or the owner allows it.
Future<bool> confirmOrganizerMoneyAccess(
  BuildContext context, {
  required String name,
  required Set<OrganizerPermission> before,
  required Set<OrganizerPermission> after,
}) async {
  if (!after.contains(OrganizerPermission.money) ||
      before.contains(OrganizerPermission.money)) {
    return true;
  }
  final l10n = context.l10n;
  final allowed = await showCatchConfirmDialog(
    context: context,
    copy: catchDialogCopy(l10n),
    title: l10n.hostOrganizerAccessMoneyTitle(name: name),
    message: l10n.hostOrganizerAccessMoneyBody,
    confirmLabel: l10n.hostOrganizerAccessMoneyConfirm,
    cancelLabel: l10n.hostOrganizerCancel,
  );
  return allowed ?? false;
}

/// Asks before moved switches are dropped. True when the owner drops them.
Future<bool> confirmOrganizerAccessLeave(BuildContext context) async {
  final l10n = context.l10n;
  final leave = await showCatchConfirmDialog(
    context: context,
    copy: catchDialogCopy(l10n),
    title: l10n.hostOrganizerAccessLeaveTitle,
    message: l10n.hostOrganizerAccessLeaveBody,
    confirmLabel: l10n.hostOrganizerAccessLeave,
    cancelLabel: l10n.hostOrganizerAccessStay,
    danger: true,
  );
  return leave ?? false;
}

/// Asks before Back drops switches the owner moved but did not save.
class OrganizerAccessScope extends StatelessWidget {
  const OrganizerAccessScope({
    super.key,
    required this.unsaved,
    required this.child,
  });

  final bool unsaved;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !unsaved,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final navigator = Navigator.of(context);
      if (await confirmOrganizerAccessLeave(context) && navigator.mounted) {
        navigator.pop();
      }
    },
    child: child,
  );
}
