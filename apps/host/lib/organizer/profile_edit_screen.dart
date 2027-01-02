import 'dart:async';

import 'package:catch_host_app/organizer/host_profile_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/host_profile.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the name, role and bio the team and guests see. A person with no
/// host profile starts from an empty name: it is never filled from their
/// guest profile.
Future<void> openHostProfileEditor(
  BuildContext context, {
  required HostProfile? hostProfile,
}) => Navigator.of(context).push<void>(
  // page-route: in-place -- takes the host profile its opener already read.
  MaterialPageRoute<void>(
    builder: (_) => HostProfileEditScreen(hostProfile: hostProfile),
  ),
);

/// The name, role and bio guests see on the host's profile, with Save. It
/// closes once they are saved; a refusal keeps what was typed.
class HostProfileEditScreen extends ConsumerStatefulWidget {
  const HostProfileEditScreen({super.key, required this.hostProfile});

  final HostProfile? hostProfile;

  @override
  ConsumerState<HostProfileEditScreen> createState() =>
      _HostProfileEditScreenState();
}

class _HostProfileEditScreenState extends ConsumerState<HostProfileEditScreen>
    with FormDraftKeeping {
  late final _name = TextEditingController(
    text: widget.hostProfile?.displayName,
  );
  late final _role = TextEditingController(text: widget.hostProfile?.roleTitle);
  late final _bio = TextEditingController(text: widget.hostProfile?.bio);
  late final Map<String, Object?> _saved;
  bool _didReset = false;

  Map<String, Object?> get _values => {
    'name': _name.text,
    'role': _role.text,
    'bio': _bio.text,
  };

  @override
  void initState() {
    super.initState();
    _saved = _values;
    for (final controller in [_name, _role, _bio]) {
      controller.addListener(keepDraft);
    }
  }

  @override
  Map<String, Object?>? get draftValues => draftChanges(_saved, _values);

  @override
  void restoreDraft(Map<String, Object?> values) {
    setState(() {
      for (final (key, controller) in [
        ('name', _name),
        ('role', _role),
        ('bio', _bio),
      ]) {
        if (values[key] case final String text) controller.text = text;
      }
    });
    showCatchNotice(context, context.l10n.hostDraftBack);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didReset) return;
    _didReset = true;
    HostProfileController.saveProfileMutation.reset(ref);
  }

  @override
  void dispose() {
    _name.dispose();
    _role.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final drop = dropDraft;
    try {
      await HostProfileController.saveProfileMutation.run(
        ref,
        (tx) => tx
            .get(hostProfileControllerProvider.notifier)
            .saveDraft(
              HostProfileDraft(
                name: _name.text.trim(),
                role: _role.text.trim(),
                bio: _bio.text.trim(),
              ),
              hasProfile: widget.hostProfile != null,
            ),
      );
      await drop();
    } on Object {
      // The banner says why.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    watchDraft('host-profile');
    final saving = ref.watch(HostProfileController.saveProfileMutation);
    ref.listen(HostProfileController.saveProfileMutation, (previous, next) {
      if ((previous?.isPending ?? false) && next.isSuccess) {
        hostWorkspaceDone(context);
      }
    });
    final states = {if (saving.isPending) WidgetState.disabled};
    // Leaving while it saves would hide whether it was saved.
    return PopScope(
      canPop: !saving.isPending,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('host-profile-edit-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            back: CatchTopBarBack(label: l10n.hostOrganizerBack),
            title: l10n.hostOrganizerSettingsNameAndBio,
          ),
          dock: CatchDock(
            primary: CatchDockAction(
              key: const ValueKey<String>('settings-profile-save'),
              label: l10n.hostOrganizerProfileSave,
              loading: saving.isPending,
              onPressed: saving.isPending || _name.text.trim().isEmpty
                  ? null
                  : () => unawaited(_save()),
            ),
          ),
          body: CatchPageBody.screen(
            children: [
              if (saving.hasError)
                CatchLocalizedErrorBanner.mutation(
                  mutation: saving,
                  context: AppErrorContext.profile,
                ),
              CatchSection(
                dividers: CatchSectionPlacement.none,
                children: [
                  CatchField.input(
                    copy: copy,
                    title: l10n.hostOrganizerProfileName,
                    contract:
                        CatchContractConstraints.hostProfileDocumentDisplayName,
                    controller: _name,
                    states: states,
                    onChanged: (_) => setState(() {}),
                  ),
                  CatchField.input(
                    copy: copy,
                    title: l10n.hostOrganizerProfileRole,
                    contract:
                        CatchContractConstraints.hostProfileDocumentRoleTitle,
                    controller: _role,
                    states: states,
                  ),
                  CatchField.input(
                    copy: copy,
                    title: l10n.hostOrganizerProfileBio,
                    contract: CatchContractConstraints.hostProfileDocumentBio,
                    controller: _bio,
                    states: states,
                    minLines: 3,
                    maxLines: 6,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
