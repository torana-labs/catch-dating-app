import 'dart:async';

import 'package:catch_host_app/programs/planner/program_branding_body.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/program_asset_upload.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// How it looks (RbProgBranding). Save runs `updateOrganizerProgram` with
/// the branding, fenced by the program revision.
class HostProgramBrandingScreen extends ConsumerStatefulWidget {
  const HostProgramBrandingScreen({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<HostProgramBrandingScreen> createState() =>
      _HostProgramBrandingScreenState();
}

class _HostProgramBrandingScreenState
    extends ConsumerState<HostProgramBrandingScreen> {
  ProgramBranding? _branding;
  bool? _showCredit;
  String? _hiddenCredit;
  bool _saving = false;
  bool _uploadingCover = false;
  String? _error;
  String? _coverError;

  Future<void> _changeCover(OrganizerProgramSettings program) async {
    final l10n = context.l10n;
    setState(() {
      _uploadingCover = true;
      _coverError = null;
    });
    try {
      final asset = await ref
          .read(programAssetUploaderProvider)
          .pickAndUpload(
            programId: widget.programId,
            kind: ProgramAssetKind.cover,
          );
      if (asset != null && mounted) {
        setState(
          () => _branding = (_branding ?? program.branding).copyWith(
            coverImagePath: asset.storagePath,
          ),
        );
      }
    } on Object {
      if (mounted) {
        setState(() => _coverError = l10n.hostProgramBrandingCoverFailed);
      }
    } finally {
      if (mounted) setState(() => _uploadingCover = false);
    }
  }

  Future<void> _save(OrganizerProgramSettings program) async {
    final l10n = context.l10n;
    final branding = _branding ?? program.branding;
    final show = _showCredit ?? program.branding.creditLine != null;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(hostProgramPlannerCommandsProvider.notifier)
          .saveBranding(
            programId: widget.programId,
            expectedRevision: program.revision,
            branding: show
                ? branding.copyWith(creditLine: branding.creditLine?.trim())
                : branding.copyWith(clearCredit: true),
          );
      refreshHostProgramIn(container, widget.programId);
      container.invalidate(programPhotosViewProvider(widget.programId, null));
      if (!mounted) return;
      hostWorkspaceBack(
        context,
        fallback: context.namedLocation(
          Routes.hostProgramWorkspaceScreen.name,
          pathParameters: {'programId': widget.programId},
        ),
      );
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = l10n.hostProgramBrandingSaveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(hostProgramControllerProvider(widget.programId));
    final program = state.program;
    final pendingCover =
        _branding != null &&
        _branding!.coverImagePath != program?.branding.coverImagePath;
    final coverUrl = pendingCover
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(programPhotosViewProvider(widget.programId, null)),
          ).value?.value.coverUrl;
    return CatchRoot(
      format: programFormat(program),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-branding-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          kicker: program?.title,
          title: l10n.hostProgramBrandingTitle,
          button: CatchTopBarAction(
            key: const ValueKey<String>('host-programme-branding-save'),
            label: l10n.hostProgramSave,
            status: _saving
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: program == null || _saving
                ? null
                : () => unawaited(_save(program)),
          ),
        ),
        body: program == null
            ? HostProgramStateBody(
                status: state.status,
                errorTitle: context.l10n.hostProgramErrorTitle,
                onRetry: () => ref
                    .read(hostProgramReadActionsProvider)
                    .refresh(hostProgramReads(widget.programId)),
              )
            : HostProgramBrandingBody(
                program: program,
                branding: _branding ?? program.branding,
                showCredit: _showCredit ?? program.branding.creditLine != null,
                error: _error,
                coverError: _coverError,
                coverUrl: coverUrl,
                uploadingCover: _uploadingCover,
                onChangeCover: () => unawaited(_changeCover(program)),
                onChanged: (next) => setState(() => _branding = next),
                onShowCredit: (show) => setState(() {
                  final current = _branding ?? program.branding;
                  _showCredit = show;
                  if (!show) _hiddenCredit = current.creditLine;
                  if (show && current.creditLine == null) {
                    _branding = current.copyWith(creditLine: _hiddenCredit);
                  }
                }),
              ),
      ),
    );
  }
}
