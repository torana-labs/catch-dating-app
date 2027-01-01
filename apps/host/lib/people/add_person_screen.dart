import 'dart:async';

import 'package:catch_host_app/people/add_person_body.dart';
import 'package:catch_host_app/people/add_person_state.dart';
import 'package:catch_host_app/people/host_customers_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Add person, opened from People: the host adds someone by name with a
/// mobile number or email and an optional private note.
///
/// Add checks the fields, then runs the existing create-contact command
/// through [hostCustomersControllerProvider] and returns the new person to
/// People, which refreshes its list. Back is blocked while the person is
/// being added; a failure keeps every value and says why over the button.
class HostAddPersonScreen extends ConsumerStatefulWidget {
  const HostAddPersonScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  ConsumerState<HostAddPersonScreen> createState() =>
      _HostAddPersonScreenState();
}

class _HostAddPersonScreenState extends ConsumerState<HostAddPersonScreen> {
  var _draft = HostPersonDraft.of();

  /// Add was pressed, so what is missing or wrong says so.
  bool _checked = false;
  bool _saving = false;
  Object? _error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopScope(
      canPop: !_saving,
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('host-add-person-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            title: l10n.hostCustomersAddTitle,
            back: CatchTopBarBack(label: l10n.hostPeopleBackToPeople),
          ),
          body: AbsorbPointer(
            absorbing: _saving,
            child: HostAddPersonBody(
              draft: _draft,
              checked: _checked,
              onDraft: (draft) => setState(() => _draft = draft),
            ),
          ),
          dock: CatchDock(
            header: switch (_error) {
              final error? => CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.customer,
              ),
              null => null,
            },
            primary: CatchDockAction(
              label: l10n.hostCustomersAdd,
              loading: _saving,
              onPressed: () => unawaited(_submit()),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_saving) return;
    final draft = _draft;
    final ready =
        draft.nameReady &&
        draft.phoneReady &&
        draft.emailReady &&
        draft.reachable;
    setState(() {
      _checked = true;
      _error = null;
      _saving = ready;
    });
    if (!ready) return;
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      // provider-graph: ownership-widget-async:_HostAddPersonScreenState._submit:await:hostCustomersControllerProvider.createCustomer watch CAT156 -- Adding a person runs the existing create-contact command; the screen holds only its local saving flag and pops the created person to People, which refreshes. Move the flag into a mutation in the CAT156 migration.
      final customer = await ref
          .read(hostCustomersControllerProvider)
          .createCustomer(
            organizerId: widget.organizerId,
            displayName: draft.sentName,
            phoneE164: draft.sentPhone,
            email: draft.sentEmail,
            initialNote: draft.sentNote,
          );
      if (mounted) hostWorkspaceDone(context, customer);
    } on Object catch (error) {
      if (mounted) setState(() => _error = writeFailure(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
