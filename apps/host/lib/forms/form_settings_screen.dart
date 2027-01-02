import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_host_app/forms/form_publish_review_sheet.dart';
import 'package:catch_host_app/forms/form_settings_body.dart';
import 'package:catch_host_app/forms/host_form_copy.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// What the settings menu can do to the form.
enum HostFormSettingsAction { preview, share, pause, resume, archive }

/// One form's settings: its details, where it is used, who can answer,
/// the WhatsApp choices it offers, its fee, its look, when it is open,
/// its consent copy, what people see after sending and its logic rules.
///
/// Reads the form editor bound to the signed-in manager. Every edit goes
/// through the editor controller, which keeps the draft and saves it a
/// moment later; Undo and Redo step through this visit's edits. The menu
/// previews, shares, pauses, resumes or archives the form, and Review and
/// publish shows what will go live before running the publish command.
class HostFormSettingsScreen extends ConsumerStatefulWidget {
  const HostFormSettingsScreen({
    super.key,
    required this.organizerId,
    required this.formId,
  });

  final String organizerId;
  final String formId;

  @override
  ConsumerState<HostFormSettingsScreen> createState() =>
      _HostFormSettingsScreenState();
}

class _HostFormSettingsScreenState
    extends ConsumerState<HostFormSettingsScreen> {
  /// Publishing or a menu command did not go through. The dock says why until
  /// the next try.
  bool _failed = false;

  HostFormEditorControllerProvider get _provider =>
      hostFormEditorControllerProvider(widget.organizerId, widget.formId);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final actor = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = actor.isSettledData ? actor.value : null;
    final value = catchAsyncStateFromAsyncValue(ref.watch(_provider));
    final notifier = ref.read(_provider.notifier);
    // A refresh may keep the last account's editor; only the bound one shows.
    final editor = value.isSettledData && notifier.editorBoundTo(uid)
        ? value.value
        : null;
    final form = editor?.editor.form;
    // Why the last press went nowhere stands over the button, not on a page
    // that may be scrolled far from it.
    final Widget? failure;
    if (!_failed || editor == null) {
      failure = null;
    } else if (editor.error == null ||
        editor.saveState != HostFormSaveState.saved) {
      failure = HostFormSettingsNotice.isNeeded(editor)
          ? HostFormSettingsNotice(state: editor, editor: notifier)
          : null;
    } else {
      failure = CatchLocalizedErrorBanner(
        editor.error!,
        context: AppErrorContext.forms,
      );
    }
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-form-settings-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostFormSettings,
          kicker: editor?.editor.definition.title,
          status: switch (editor?.saveState) {
            // The page says what to do about these.
            null ||
            HostFormSaveState.failed ||
            HostFormSaveState.conflict => null,
            _ => hostFormSaveLabel(context, editor!),
          },
          back: CatchTopBarBack(label: l10n.hostFormsBack),
          actions: [
            if (editor != null && (editor.canUndo || editor.canRedo)) ...[
              CatchIconAction.toolbar(
                key: const ValueKey<String>('host-form-settings-undo'),
                icon: CatchIcons.undo,
                tooltip: l10n.hostFormUndo,
                onPressed: editor.canUndo ? notifier.undo : null,
              ),
              CatchIconAction.toolbar(
                key: const ValueKey<String>('host-form-settings-redo'),
                icon: CatchIcons.redo,
                tooltip: l10n.hostFormRedo,
                onPressed: editor.canRedo ? notifier.redo : null,
              ),
            ],
            if (form != null)
              HostFormLifecycleMenu(
                status: form.status,
                published: form.activeVersionId != null,
                onSelected: (action) => unawaited(_run(action)),
              ),
          ],
        ),
        body: HostFormSettingsBody(
          organizerId: widget.organizerId,
          accountId: uid,
          data: editor != null
              ? CatchData.ready(editor)
              : value.hasError
              ? catchDataFailed(
                  context,
                  value.error!,
                  failed: l10n.hostFormLoadFailed,
                  errorContext: AppErrorContext.forms,
                  onRetry: notifier.reload,
                )
              : const CatchData.loading(),
          editor: notifier,
          showNotice: failure is! HostFormSettingsNotice,
        ),
        dock: editor == null || form!.status == HostFormLifecycleStatus.archived
            ? null
            : CatchDock(
                header: failure,
                primary: CatchDockAction(
                  label: form.status == HostFormLifecycleStatus.published
                      ? l10n.hostFormReviewPublishChanges
                      : l10n.hostFormReviewPublish,
                  loading: editor.operationInProgress,
                  onPressed: () => unawaited(_reviewAndPublish(editor)),
                ),
              ),
      ),
    );
  }

  Future<void> _run(HostFormSettingsAction action) async {
    final lifecycle = switch (action) {
      HostFormSettingsAction.preview => null,
      HostFormSettingsAction.share => null,
      HostFormSettingsAction.pause => HostFormLifecycleAction.pause,
      HostFormSettingsAction.resume => HostFormLifecycleAction.resume,
      HostFormSettingsAction.archive => HostFormLifecycleAction.archive,
    };
    if (lifecycle == null) {
      _open(
        action == HostFormSettingsAction.preview
            ? Routes.hostFormPreviewScreen
            : Routes.hostFormShareScreen,
      );
      return;
    }
    await _command((editor) => editor.setLifecycle(lifecycle));
  }

  void _open(Routes route) => unawaited(
    context.pushNamed(
      route.name,
      pathParameters: {'formId': widget.formId},
      queryParameters: {'organizerId': widget.organizerId},
    ),
  );

  Future<bool> _command(
    Future<bool> Function(HostFormEditorController editor) command,
  ) async {
    setState(() => _failed = false);
    // provider-graph: ownership-widget-async-callback:_HostFormSettingsScreenState._command:await:command watch CAT156 -- Every command is HostFormEditorController's own, which owns the write and its error. The screen keeps only that its last press failed, so another page's failure is not said here.
    final done = await command(ref.read(_provider.notifier));
    if (mounted && !done) setState(() => _failed = true);
    return done;
  }

  Future<void> _reviewAndPublish(HostFormEditorState state) async {
    final choice = await showHostFormPublishReview(context, state: state);
    if (!mounted) return;
    switch (choice) {
      case HostFormPublishReviewChoice.preview:
        _open(Routes.hostFormPreviewScreen);
      case HostFormPublishReviewChoice.publish:
        final published = await _command((editor) => editor.publish());
        if (published && mounted) {
          showCatchNotice(context, context.l10n.hostFormPublished);
        }
      case null:
    }
  }
}

/// The settings menu: preview and share the form, and pause, resume or
/// archive it as its status allows.
class HostFormLifecycleMenu extends StatelessWidget {
  const HostFormLifecycleMenu({
    super.key,
    required this.status,
    required this.published,
    required this.onSelected,
  });

  final HostFormLifecycleStatus status;

  /// A version is live, so the form has a link to share.
  final bool published;
  final ValueChanged<HostFormSettingsAction> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchActionMenu<HostFormSettingsAction>(
      key: const ValueKey<String>('host-form-settings-menu'),
      tooltip: l10n.hostFormsActions,
      onSelected: onSelected,
      items: [
        CatchActionMenuItem(
          value: HostFormSettingsAction.preview,
          label: l10n.hostFormPreview,
          icon: CatchIcons.show,
        ),
        if (published)
          CatchActionMenuItem(
            value: HostFormSettingsAction.share,
            label: l10n.hostFormShare,
            icon: CatchIcons.share,
          ),
        if (status == HostFormLifecycleStatus.published)
          CatchActionMenuItem(
            value: HostFormSettingsAction.pause,
            label: l10n.hostFormsPause,
            icon: CatchIcons.pause,
          ),
        if (status == HostFormLifecycleStatus.paused)
          CatchActionMenuItem(
            value: HostFormSettingsAction.resume,
            label: l10n.hostFormsResume,
            icon: CatchIcons.play,
          ),
        if (status != HostFormLifecycleStatus.archived)
          CatchActionMenuItem(
            value: HostFormSettingsAction.archive,
            label: l10n.hostFormsArchive,
            icon: CatchIcons.archive,
            isDestructive: true,
          ),
      ],
    );
  }
}
