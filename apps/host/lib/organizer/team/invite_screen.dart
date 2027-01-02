import 'dart:async';

import 'package:catch_host_app/organizer/team/access_section.dart';
import 'package:catch_host_app/organizer/team/host_team_management_controller.dart';
import 'package:catch_host_app/organizer/team/invite_state.dart';
import 'package:catch_host_app/organizer/team/team_host_scope.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Adds someone to the team by phone, with what they can do chosen first.
/// Everything starts off.
class OrganizerInviteScreen extends StatelessWidget {
  const OrganizerInviteScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  Widget build(BuildContext context) => OrganizerTeamOwnerScope(
    organizerId: organizerId,
    builder: (context, organizer, _) =>
        OrganizerInviteForm(organizer: organizer),
  );
}

/// The new host's phone number and switches, sent together.
class OrganizerInviteForm extends ConsumerStatefulWidget {
  const OrganizerInviteForm({super.key, required this.organizer});

  final Organizer organizer;

  @override
  ConsumerState<OrganizerInviteForm> createState() =>
      _OrganizerInviteFormState();
}

class _OrganizerInviteFormState extends ConsumerState<OrganizerInviteForm> {
  String _phone = '';
  Set<OrganizerPermission> _can = const {};
  OrganizerInviteFailure? _failure;

  /// From the tap on Add until its answer, the question included.
  bool _sending = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final dialCode = marketForCityName(widget.organizer.location).dialCode;
    final ready = organizerInvitePhoneReady(_phone);
    return OrganizerAccessScope(
      unsaved: (_phone.isNotEmpty || _can.isNotEmpty) && !_sending,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('host-organizer-invite-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: l10n.hostOrganizerInviteTitle,
            kicker: l10n.hostOrganizerTeamTitle,
            back: CatchTopBarBack(label: l10n.hostOrganizerBack),
          ),
          dock: CatchDock(
            header: switch (_failure) {
              null => null,
              final failure => CatchNotice.inline(
                tone: CatchNoticeTone.danger,
                body: switch (failure) {
                  OrganizerInviteFailure.noProfile =>
                    l10n.hostOrganizerInviteNotFound,
                  OrganizerInviteFailure.alreadyHere =>
                    l10n.hostOrganizerInviteAlready,
                  OrganizerInviteFailure.other =>
                    l10n.hostOrganizerInviteFailed,
                },
              ),
            },
            primary: CatchDockAction(
              key: const ValueKey<String>('organizer-invite-add'),
              label: l10n.hostOrganizerInviteAdd,
              loading: _sending,
              onPressed: ready && !_sending
                  ? () => unawaited(_add(dialCode))
                  : null,
            ),
          ),
          body: CatchPageBody.screen(
            children: [
              CatchSection(
                dividers: CatchSectionPlacement.none,
                children: [
                  CatchStack(
                    children: [
                      CatchField.input(
                        key: const ValueKey<String>('organizer-invite-phone'),
                        copy: catchFieldCopy(l10n),
                        title: l10n.hostOrganizerInvitePhone,
                        contract: CatchContractConstraints
                            .addOrganizerManagerCallablePayloadPhoneNumber,
                        placeholder: l10n.hostOrganizerInvitePhonePlaceholder,
                        prefixText: '$dialCode ',
                        keyboardType: TextInputType.phone,
                        initialValue: _phone,
                        onChanged: (phone) => setState(() {
                          _phone = phone;
                          _failure = null;
                        }),
                      ),
                      OrganizerAccessText(
                        _can.isEmpty
                            ? l10n.hostOrganizerInviteOffNote
                            : l10n.hostOrganizerInviteOnNote,
                      ),
                    ],
                  ),
                ],
              ),
              ...organizerAccessSections(
                context,
                can: _can,
                onChanged: _sending
                    ? null
                    : (next) => setState(() => _can = next),
              ),
              OrganizerAccessText(l10n.hostOrganizerAccessOwnerOnly),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _add(String dialCode) async {
    if (_sending) return;
    final l10n = context.l10n;
    setState(() {
      _sending = true;
      _failure = null;
    });
    try {
      if (!await confirmOrganizerMoneyAccess(
        context,
        name: l10n.hostOrganizerInviteThem,
        before: const {},
        after: _can,
      )) {
        return;
      }
      if (!mounted) return;
      await HostTeamManagementController.addHostMutation.run(
        ref,
        (tx) => tx
            .get(hostTeamManagementControllerProvider.notifier)
            .addHostByPhone(
              organizerId: widget.organizer.id,
              phoneNumber: organizerInvitePhone(_phone, dialCode: dialCode),
              permissions: _can,
            ),
      );
      if (!mounted) return;
      showCatchNotice(context, l10n.hostOrganizerInviteSent);
      hostWorkspaceDone(context);
    } on Object catch (error) {
      if (mounted) {
        setState(() => _failure = OrganizerInviteFailure.of(error));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}
