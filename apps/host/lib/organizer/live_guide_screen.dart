import 'package:catch_host_app/organizer/edit/host_organizer_defaults_saver.dart';
import 'package:catch_host_app/organizer/edit/host_organizer_edit_controller.dart';
import 'package:catch_host_app/organizer/live_guide_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_organizers/domain/update_organizer_patch.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The live event guide every new event of this organizer starts with: on
/// or off, and the ready-to-run plan for its main activity.
///
/// It reads the organizer through [watchHostOrganizerScope] and saves each
/// change through the existing organizer update as host defaults, queued
/// and reconciled by [HostOrganizerDefaultsSaver]. Someone
/// who can't change events sees whether it is on.
class OrganizerLiveGuideScreen extends ConsumerWidget {
  const OrganizerLiveGuideScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: organizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final member = scope == null || organizer == null
        ? null
        : ref.watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: scope.uid),
            ),
          );
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-organizer-live-guide-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostsHostOrganizerEditTabLabelLiveEventGuide,
          back: CatchTopBarBack(label: l10n.hostOrganizerBack),
        ),
        body: organizer == null || member == null
            ? HostOrganizerScopeBody(
                gap: read.gap,
                error: read.error,
                onRetry: () =>
                    ref.read(hostOrganizerReadActionsProvider).retryScope(),
              )
            : OrganizerLiveGuideEditor(
                key: ValueKey<String>(organizer.id),
                organizer: organizer,
                canEdit: member.has(OrganizerPermission.events),
              ),
      ),
    );
  }
}

/// The guide editor for one loaded organizer. It holds the defaults saver
/// while the guide is open, so the screen keys it by organizer id and a new
/// organizer starts a new saver. A host who can't change events only reads.
class OrganizerLiveGuideEditor extends ConsumerStatefulWidget {
  const OrganizerLiveGuideEditor({
    super.key,
    required this.organizer,
    required this.canEdit,
  });

  final Organizer organizer;
  final bool canEdit;

  @override
  ConsumerState<OrganizerLiveGuideEditor> createState() =>
      _OrganizerLiveGuideEditorState();
}

class _OrganizerLiveGuideEditorState
    extends ConsumerState<OrganizerLiveGuideEditor> {
  /// Outlives this page, so that the last words typed are saved when it closes.
  late final ProviderContainer _container;
  late final HostOrganizerDefaultsSaver _saver = HostOrganizerDefaultsSaver(
    initial: widget.organizer.hostDefaults,
    writer: (defaults) =>
        HostOrganizerEditController.updateOrganizerMutation.run(
          _container,
          (tx) => tx
              .get(hostOrganizerEditControllerProvider)
              .updateOrganizer(
                organizerId: widget.organizer.id,
                patch: UpdateOrganizerPatch(hostDefaults: defaults),
              ),
        ),
    pause: CatchMotion.saveDebounce,
    errorMessageFor: (error) => appErrorMessage(
      error,
      l10n: context.l10n,
      context: AppErrorContext.organizer,
    ),
  )..addListener(_changed);

  @override
  void initState() {
    super.initState();
    _container = ProviderScope.containerOf(context, listen: false);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant OrganizerLiveGuideEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _saver.reconcile(widget.organizer.hostDefaults);
  }

  @override
  void dispose() {
    _saver
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OrganizerLiveGuideBody(
    defaults: widget.canEdit
        ? _saver.optimistic
        : widget.organizer.hostDefaults,
    editable: widget.canEdit,
    errorMessage: _saver.errorMessage,
    onChanged: (update) => _saver.apply(
      (current) => current.copyWithEventSuccessForActivity(
        activityKind: current.primaryActivityKind,
        defaults: update(
          current.eventSuccessForActivity(current.primaryActivityKind),
        ),
      ),
    ),
  );
}
