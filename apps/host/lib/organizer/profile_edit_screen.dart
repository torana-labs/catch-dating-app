import 'dart:async';

import 'package:catch_host_app/organizer/host_profile_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/host_profile.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The typed fields here whose length the server limits.
enum _ProfileField { name, role, bio }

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
  late String _name = widget.hostProfile?.displayName ?? '';
  late String _role = widget.hostProfile?.roleTitle ?? '';
  late String _bio = widget.hostProfile?.bio ?? '';
  late final Map<String, Object?> _saved;
  bool _didReset = false;

  Map<String, Object?> get _values => {
    'name': _name,
    'role': _role,
    'bio': _bio,
  };

  @override
  void initState() {
    super.initState();
    _saved = _values;
  }

  @override
  Map<String, Object?>? get draftValues => draftChanges(_saved, _values);

  @override
  void restoreDraft(Map<String, Object?> values) {
    setState(() {
      if (values['name'] case final String text) _name = text;
      if (values['role'] case final String text) _role = text;
      if (values['bio'] case final String text) _bio = text;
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

  void _edit(VoidCallback change) {
    setState(change);
    keepDraft();
  }

  static final _limits = <Object, CatchFieldLimits>{
    _ProfileField.name:
        CatchContractConstraints.hostProfileDocumentDisplayName.limits,
    _ProfileField.role:
        CatchContractConstraints.hostProfileDocumentRoleTitle.limits.whenGiven,
    _ProfileField.bio:
        CatchContractConstraints.hostProfileDocumentBio.limits.whenGiven,
  };

  Future<void> _save() async {
    final drop = dropDraft;
    try {
      await HostProfileController.saveProfileMutation.run(
        ref,
        (tx) => tx
            .get(hostProfileControllerProvider.notifier)
            .saveDraft(
              HostProfileDraft(
                name: _name.trim(),
                role: _role.trim(),
                bio: _bio.trim(),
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
    watchDraft('host-profile');
    final saving = ref.watch(HostProfileController.saveProfileMutation);
    ref.listen(HostProfileController.saveProfileMutation, (previous, next) {
      if ((previous?.isPending ?? false) && next.isSuccess) {
        hostWorkspaceDone(context);
      }
    });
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
            header: switch (failedMutationError(saving)) {
              final error? => CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.profile,
              ),
              null => null,
            },
            primary: CatchDockAction(
              key: const ValueKey<String>('settings-profile-save'),
              label: l10n.hostOrganizerProfileSave,
              loading: saving.isPending,
              onPressed: _name.trim().isEmpty ? null : () => unawaited(_save()),
            ),
          ),
          body: AbsorbPointer(
            absorbing: saving.isPending,
            child: CatchFormScope(
              limits: _limits,
              child: CatchPageBody.sections([
                CatchStack(
                  children: [
                    CatchTextField(
                      field: _ProfileField.name,
                      label: l10n.hostOrganizerProfileName,
                      mode: CatchTextFieldMode.name,
                      value: _name,
                      onChanged: (name) => _edit(() => _name = name),
                    ),
                    CatchTextField(
                      field: _ProfileField.role,
                      label: l10n.hostOrganizerProfileRole,
                      optional: true,
                      value: _role,
                      onChanged: (role) => _edit(() => _role = role),
                    ),
                    CatchTextField.paragraph(
                      field: _ProfileField.bio,
                      label: l10n.hostOrganizerProfileBio,
                      optional: true,
                      value: _bio,
                      onChanged: (bio) => _edit(() => _bio = bio),
                    ),
                  ],
                ),
              ], lane: CatchPageBodySize.reading),
            ),
          ),
        ),
      ),
    );
  }
}
