import 'dart:async';

import 'package:catch_host_app/organizer/edit/host_organizer_edit_controller.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/page_edit_body.dart';
import 'package:catch_host_app/organizer/page_edit_preview.dart';
import 'package:catch_host_app/organizer/page_edit_state.dart';
import 'package:catch_host_app/organizer/page_proof_sheet.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_page_proof_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/drafts/form_draft_keeping.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Your page: the logo, photos, fields and kinds of night the public page
/// shows. It keeps the typed draft on this phone until Save changes sends it through the
/// existing organizer update; a new, moved or removed logo or photo is sent
/// straight away through the existing media update. The organizer listener
/// brings the result back.
///
/// A wide window shows the guest page beside it, with the draft's words on
/// it; a phone opens the page from the bar instead.
class OrganizerPageEditScreen extends ConsumerStatefulWidget {
  const OrganizerPageEditScreen({super.key, this.initialOrganizerId});

  final String? initialOrganizerId;

  @override
  ConsumerState<OrganizerPageEditScreen> createState() =>
      _PageEditScreenState();
}

class _PageEditScreenState extends ConsumerState<OrganizerPageEditScreen>
    with FormDraftKeeping {
  PageEditDraft? _draft;

  /// The page as it stands, which the draft changes.
  PageEditDraft? _page;
  String? _draftFor;
  bool _mediaPending = false;

  /// Why the last photo, or the logo, was not picked or saved.
  String? _mediaProblem;
  String? _logoProblem;
  bool _logoPending = false;

  /// The photo being moved or taken off, by its place.
  int? _photoPending;

  /// Photos picked but not yet on the page, by id: the latest input to send
  /// (already uploaded once it has been) and its upload state.
  final Map<String, ({HostOrganizerMediaInput input, ImageUploadJobState job})>
  _uploads = {};

  /// This page's own save, so what fails on another page isn't said here.
  static Mutation<void> _pageSave(String? organizerId) =>
      HostOrganizerEditController.updateOrganizerMutation('page/$organizerId');

  @override
  Map<String, Object?>? get draftValues {
    final page = _page;
    final changed = page == null ? null : _draft?.changedFrom(page);
    return changed == null || changed.isEmpty ? null : changed;
  }

  @override
  void restoreDraft(Map<String, Object?> values) {
    setState(() {
      _draft = _draft?.withChanges(values);
    });
    if (draftValues != null) {
      showCatchNotice(context, context.l10n.hostDraftBack);
    }
  }

  /// Changes the draft, which this phone keeps until it is saved.
  void _change(PageEditDraft Function(PageEditDraft draft) change) {
    setState(() => _draft = change(_draft!));
    keepDraft();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: widget.initialOrganizerId),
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
    final save = ref.watch(_pageSave(organizer?.id));
    final saving = save.isPending;
    final failure = failedMutationError(save);

    ref.watch(
      organizerPagePreviewRefreshProvider(
        organizerId: widget.initialOrganizerId,
      ),
    );

    final Widget body;
    OrganizerPageEditState? state;
    if (scope == null || organizer == null) {
      body = HostOrganizerScopeBody(
        gap: read.gap,
        error: read.error,
        onRetry: () => ref.read(hostOrganizerReadActionsProvider).retryScope(),
      );
    } else {
      if (_draftFor != organizer.id) {
        _draftFor = organizer.id;
        _mediaProblem = null;
        _logoProblem = null;
        _draft = PageEditDraft.of(organizer);
      }
      _page = PageEditDraft.of(organizer);
      watchDraft('organizer-page/${organizer.id}');
      final pageUri = organizerPageUri(organizer);
      state = OrganizerPageEditState(
        organizer: organizer,
        draft: _draft!,
        isOwner: member!.isOwner,
        can: member.can,
        ownerName: member.ownerName,
        saving: saving,
        mediaPending: _mediaPending,
        mediaProblem: _mediaProblem,
        logoProblem: _logoProblem,
        photoPending: _photoPending,
        logoPending: _logoPending,
        pageLink: pageUri == null ? null : organizerPageLink(pageUri),
        uploads: [
          for (final MapEntry(:key, :value) in _uploads.entries)
            PageEditUpload(id: key, job: value.job),
        ],
      );
      body = OrganizerPageEditBody(
        state: state,
        onField: (field, value) => _change(
          (draft) => switch (field) {
            PageEditField.name => draft.copyWith(name: value),
            PageEditField.about => draft.copyWith(about: value),
            PageEditField.area => draft.copyWith(area: value),
            PageEditField.instagram => draft.copyWith(instagram: value),
            PageEditField.phone => draft.copyWith(phone: value),
            PageEditField.email => draft.copyWith(email: value),
          },
        ),
        onType: (type) => _change((draft) => draft.copyWith(type: type)),
        onCity: (city) => _change((draft) => draft.copyWith(city: city)),
        onFormat: (format) => _change((draft) => draft.toggle(format)),
        onListed: (listed) =>
            _change((draft) => draft.copyWith(listed: listed)),
        onLogo: () => unawaited(_logoOptions(organizer)),
        onAddPhotos: () => unawaited(_addPhotos(organizer)),
        onPhoto: (index) => unawaited(_photoOptions(organizer, index)),
        onRetryUpload: (_) => unawaited(_sendUploads(organizer)),
        onDropUpload: (id) => unawaited(_dropUpload(id)),
      );
    }

    final shown = state;
    final dirty = shown?.dirty ?? false;
    return HostNavigationWorkspace(
      spec: HostEditorWorkspace(
        editor: Builder(
          builder: (context) => CatchRoot(
            child: CatchScreen(
              key: const ValueKey<String>('host-organizer-page-edit-screen'),
              topBar: CatchTopBar(
                variant: CatchTopBarVariant.tool,
                title: l10n.hostOrganizerPageEditTitle,
                kicker: shown?.pageLink,
                back: CatchTopBarBack(label: l10n.hostOrganizerBack),
                // Beside the editor the page is in view already.
                action:
                    organizer == null ||
                        !(context
                                .dependOnInheritedWidgetOfExactType<
                                  CatchWorkspacePaneScope
                                >()
                                ?.isSinglePane ??
                            true)
                    ? null
                    : CatchTopBarAction(
                        label: l10n.hostOrganizerPagePreview,
                        onPressed: () => context.pushNamed(
                          Routes.hostOrganizerDetailScreen.name,
                          pathParameters: {'organizerId': organizer.id},
                          extra: organizer,
                        ),
                      ),
              ),
              body: body,
              dock: shown == null
                  ? null
                  : CatchDock(
                      // "It may have been saved" is over once it was.
                      header:
                          failure != null &&
                              (dirty || !isUnconfirmedWrite(failure))
                          ? CatchLocalizedErrorBanner(
                              failure,
                              context: AppErrorContext.organizer,
                            )
                          : null,
                      primary: CatchDockAction(
                        label: l10n.hostOrganizerPageSave,
                        loading: saving,
                        onPressed: shown.canSave
                            ? () => unawaited(_save(shown))
                            : null,
                      ),
                      secondary: CatchDockAction(
                        label: l10n.hostOrganizerPageDiscard,
                        onPressed: dirty
                            ? () {
                                if (!saving) _discard();
                              }
                            : null,
                      ),
                    ),
            ),
          ),
        ),
        showPreview: shown != null,
        preview: shown == null
            ? const SizedBox.shrink()
            : OrganizerPageEditPreview(
                organizer: shown.organizer,
                draft: shown.draft,
              ),
      ),
    );
  }

  void _discard() {
    _pageSave(_draftFor).reset(ref);
    setState(() {
      _draftFor = null;
      _draft = null;
    });
    unawaited(dropDraft());
  }

  Future<void> _save(OrganizerPageEditState state) async {
    final patch = state.draft.patchFor(state.organizer, isOwner: state.isOwner);
    if (patch.isEmpty) return;
    var proofNeeded = false;
    final drop = dropDraft;
    try {
      await _pageSave(state.organizer.id).run(ref, (tx) async {
        try {
          final actions = tx.get(hostOrganizerEditControllerProvider);
          if (state.draft.savesWordsFirst(state.organizer)) {
            await actions.updateOrganizer(
              organizerId: state.organizer.id,
              patch: state.draft
                  .copyWith(listed: false)
                  .patchFor(state.organizer, isOwner: state.isOwner),
            );
          }
          await actions.updateOrganizer(
            organizerId: state.organizer.id,
            patch: patch,
          );
        } on Object catch (error) {
          // The page needs one more step, which is not a failure to show.
          if (!isOrganizerProofNeeded(error)) rethrow;
          proofNeeded = true;
        }
      });
    } on Object {
      // The notice over Save says why; the draft stays to retry.
      return;
    }
    if (!proofNeeded) await drop();
    if (!mounted) return;
    if (proofNeeded) return _proveThenSave(state);
    showCatchNotice(context, context.l10n.hostOrganizerPageSaved);
    hostWorkspaceDone(context);
  }

  /// A page filled from an Instagram or Luma link goes public once its owner
  /// shows that page is theirs; then the same save goes through.
  Future<void> _proveThenSave(OrganizerPageEditState state) async {
    final proven = await showCatchBottomSheet<bool>(
      context: context,
      builder: (_) => OrganizerPageProofSheet(organizerId: state.organizer.id),
    );
    if ((proven ?? false) && mounted) await _save(state);
  }

  /// What [pick] gives, or null once a pick that failed has been said, such as
  /// photos not being allowed in the phone's settings.
  Future<T?> _picked<T>(Future<T> pick, {bool logo = false}) async {
    try {
      return await pick;
    } on Object catch (error) {
      _sayMedia(error, logo: logo);
      return null;
    }
  }

  /// Says under the photos, or the logo, why a picture was not picked or
  /// saved, until the next one is tried.
  void _sayMedia(Object error, {required bool logo}) {
    if (!mounted) return;
    final problem = appErrorMessage(
      error,
      l10n: context.l10n,
      context: AppErrorContext.organizer,
    );
    setState(() => logo ? _logoProblem = problem : _mediaProblem = problem);
  }

  /// With no logo yet the picker opens at once; one that is there can be
  /// changed or taken off.
  Future<void> _logoOptions(Organizer organizer) async {
    if (organizer.logoPhotoUrl == null) return _changeLogo(organizer);
    final l10n = context.l10n;
    final action = await showCatchBottomSheet<_LogoAction>(
      context: context,
      builder: (sheetContext) => CatchSheet.sections([
        CatchSection(
          children: [
            for (final (action, label) in [
              (_LogoAction.change, l10n.hostOrganizerPageChangeLogo),
              (_LogoAction.remove, l10n.hostOrganizerPageRemoveLogo),
            ])
              CatchMenuRow<_LogoAction>.sheet(
                key: ValueKey<String>('page-edit-logo-${action.name}'),
                item: CatchMenuItem<_LogoAction>(
                  value: action,
                  label: label,
                  danger: action == _LogoAction.remove,
                ),
                onSelected: (value, _) => Navigator.of(sheetContext).pop(value),
              ),
          ],
        ),
      ], title: l10n.hostOrganizerPageLogo),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _LogoAction.change:
        await _changeLogo(organizer);
      case _LogoAction.remove:
        await _removeLogo(organizer);
    }
  }

  Future<void> _changeLogo(Organizer organizer) async {
    final actions = ref.read(hostOrganizerEditControllerProvider);
    // provider-graph: ownership-widget-async:_PageEditScreenState._changeLogo:await:hostOrganizerEditControllerProvider.pickOrganizerLogo watch CAT156 -- Picking a logo opens the system picker through the organizer edit controller; the widget only hands the picked image to the media save. Move the flow into a generated owner in the CAT156 migration.
    final logo = await _picked(actions.pickOrganizerLogo(), logo: true);
    if (logo == null || !mounted) return;
    // provider-graph: ownership-widget-async:_PageEditScreenState._changeLogo:await:hostOrganizerEditControllerProvider.updateOrganizerMedia watch CAT156 -- The logo save runs through the organizer edit media mutation, which owns its pending and error; the widget keeps only the local flag that shows the logo is uploading. Move the flag into the mutation state in the CAT156 migration.
    await _runMedia(
      () => actions.updateOrganizerMedia(organizer: organizer, logo: logo),
      logo: true,
    );
  }

  Future<void> _addPhotos(Organizer organizer) async {
    final actions = ref.read(hostOrganizerEditControllerProvider);
    // provider-graph: ownership-widget-async:_PageEditScreenState._addPhotos:await:hostOrganizerEditControllerProvider.pickOrganizerPhotos watch CAT156 -- Picking photos opens the system picker through the organizer edit controller; the widget only queues the picked images in its local upload list, which is per-photo progress feedback, not business data. Move the queue into a generated owner in the CAT156 migration.
    final picked = await _picked(actions.pickOrganizerPhotos());
    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() {
      for (final photo in picked) {
        _uploads[photo.id] = (
          input: HostNewOrganizerPhotoInput(id: photo.id, image: photo.image),
          job: const ImageUploadJobState.queued(),
        );
      }
    });
    await _sendUploads(organizer);
  }

  /// Sends every photo still waiting with the ones on the page. Each shows
  /// its progress; one that fails stays with Retry, and the ones that did
  /// upload are not sent again.
  Future<void> _sendUploads(Organizer organizer) async {
    if (_uploads.isEmpty) return;
    setState(() {
      for (final id in [..._uploads.keys]) {
        _uploads[id] = (
          input: _uploads[id]!.input,
          job: const ImageUploadJobState.queued(),
        );
      }
    });
    // provider-graph: ownership-widget-async:_PageEditScreenState._sendUploads:await:hostOrganizerEditControllerProvider.updateOrganizerMedia watch CAT156 -- The save runs through the organizer edit media mutation, which owns its pending and error; the widget keeps per-photo upload progress and the Retry or Remove state for photos that failed. Move that queue into a generated owner in the CAT156 migration.
    final result = await _runMedia(
      () => ref
          .read(hostOrganizerEditControllerProvider)
          .updateOrganizerMedia(
            organizer: organizer,
            photoInputs: [
              ..._existingPhotos(organizer),
              for (final upload in _uploads.values) upload.input,
            ],
            onProgress: (progress) {
              final upload = _uploads[progress.id];
              if (upload == null || !mounted) return;
              setState(
                () => _uploads[progress.id] = (
                  input: upload.input,
                  job: progress.state,
                ),
              );
            },
          ),
      keepFailures: true,
    );
    if (!mounted) return;
    if (result == null) {
      // The page did not take the photos and what uploaded was let go, so
      // each one says it failed and Retry sends it again from the start.
      setState(() {
        for (final MapEntry(key: id, value: upload) in {..._uploads}.entries) {
          _uploads[id] = (
            input: switch (upload.input) {
              HostNewOrganizerPhotoInput(:final id, :final image) =>
                HostNewOrganizerPhotoInput(id: id, image: image),
              final other => other,
            },
            job: const ImageUploadJobState(stage: ImageUploadJobStage.failed),
          );
        }
      });
      return;
    }
    final resolved = {
      for (final input
          in result.photoInputs ?? const <HostOrganizerMediaInput>[])
        input.id: input,
    };
    setState(() {
      if (!result.hasFailures) {
        _uploads.clear();
        return;
      }
      for (final id in [..._uploads.keys]) {
        final error = result.failures[id];
        _uploads[id] = (
          input: resolved[id] ?? _uploads[id]!.input,
          job: error == null
              ? const ImageUploadJobState(
                  stage: ImageUploadJobStage.complete,
                  progress: 1,
                )
              : ImageUploadJobState(
                  stage: ImageUploadJobStage.failed,
                  error: error,
                ),
        );
      }
    });
  }

  /// Lets a failed photo go, discarding what it uploaded.
  Future<void> _dropUpload(String id) async {
    final upload = _uploads[id];
    if (upload == null) return;
    setState(() {
      _uploads.remove(id);
      // With nothing left to send again, there is nothing to try again.
      if (_uploads.isEmpty) _mediaProblem = null;
    });
    // provider-graph: ownership-widget-async:_PageEditScreenState._dropUpload:await:hostOrganizerEditControllerProvider.discardOrganizerMedia watch CAT156 -- Discarding a failed photo is storage cleanup through the organizer edit controller after the widget drops it from its local upload list. Move the list into a generated owner in the CAT156 migration.
    await ref
        .read(hostOrganizerEditControllerProvider)
        .discardOrganizerMedia(photoInputs: [upload.input]);
  }

  /// Moves a photo, makes it the cover or takes it off the page.
  Future<void> _photoOptions(Organizer organizer, int index) async {
    final l10n = context.l10n;
    final count = organizer.organizerPhotos.length;
    final action = await showCatchBottomSheet<_PhotoAction>(
      context: context,
      builder: (sheetContext) => CatchSheet.sections([
        CatchSection(
          children: [
            for (final (action, label, enabled) in [
              (
                _PhotoAction.cover,
                l10n.coreOrderedPhotoPickerActionSetAsCover,
                index > 0,
              ),
              (
                _PhotoAction.earlier,
                l10n.coreOrderedPhotoPickerActionMoveEarlier,
                index > 0,
              ),
              (
                _PhotoAction.later,
                l10n.coreOrderedPhotoPickerActionMoveLater,
                index < count - 1,
              ),
              (
                _PhotoAction.remove,
                l10n.coreOrderedPhotoPickerActionRemove,
                true,
              ),
            ])
              CatchMenuRow<_PhotoAction>.sheet(
                key: ValueKey<String>('page-edit-photo-${action.name}'),
                item: CatchMenuItem<_PhotoAction>(
                  value: action,
                  label: label,
                  enabled: enabled,
                  danger: action == _PhotoAction.remove,
                ),
                onSelected: (value, _) => Navigator.of(sheetContext).pop(value),
              ),
          ],
        ),
      ], title: l10n.coreOrderedPhotoPickerActionPhotoOptions),
    );
    if (action == null || !mounted) return;
    final photos = _existingPhotos(organizer);
    final to = switch (action) {
      _PhotoAction.cover => 0,
      _PhotoAction.earlier => index - 1,
      _PhotoAction.later => index + 1,
      _PhotoAction.remove => null,
    };
    if (to == null) return _removePhoto(organizer, index);
    photos.insert(to, photos.removeAt(index));
    await _runMedia(
      () => ref
          .read(hostOrganizerEditControllerProvider)
          .updateOrganizerMedia(organizer: organizer, photoInputs: photos),
      photo: index,
    );
  }

  Future<void> _removeLogo(Organizer organizer) async => _runMedia(
    () => ref
        .read(hostOrganizerEditControllerProvider)
        .updateOrganizerMedia(organizer: organizer, removeLogo: true),
    logo: true,
  );

  Future<void> _removePhoto(Organizer organizer, int index) async {
    final l10n = context.l10n;
    final confirmed = await showCatchAdaptiveDialog<bool>(
      context: context,
      title: l10n.hostOrganizerPagePhotoRemoveTitle,
      message: l10n.hostOrganizerPagePhotoRemoveBody,
      actions: [
        CatchDialogAction(label: l10n.hostOrganizerCancel, value: false),
        CatchDialogAction(
          label: l10n.hostOrganizerPagePhotoRemove,
          value: true,
          isDestructive: true,
        ),
      ],
    );
    if (confirmed != true || !mounted) return;
    final photos = _existingPhotos(organizer)..removeAt(index);
    await _runMedia(
      () => ref
          .read(hostOrganizerEditControllerProvider)
          .updateOrganizerMedia(organizer: organizer, photoInputs: photos),
      photo: index,
    );
  }

  List<HostOrganizerMediaInput> _existingPhotos(Organizer organizer) => [
    for (final photo in [
      ...organizer.organizerPhotos,
    ]..sort((a, b) => a.position.compareTo(b.position)))
      HostExistingOrganizerPhotoInput(photo),
  ];

  /// Runs one media update, for the [logo] or a [photo] already on the page,
  /// which show that they are changing. A failed upload is said once; it is
  /// discarded, unless [keepFailures] leaves it for the caller to offer Retry.
  Future<HostOrganizerMediaSaveResult?> _runMedia(
    Future<HostOrganizerMediaSaveResult> Function() update, {
    bool keepFailures = false,
    bool logo = false,
    int? photo,
  }) async {
    setState(() {
      _mediaPending = true;
      _logoPending = logo;
      _photoPending = photo;
      logo ? _logoProblem = null : _mediaProblem = null;
    });
    try {
      // provider-graph: ownership-widget-async-callback:_PageEditScreenState._runMedia:await:update watch CAT156 -- The media save runs through the organizer edit mutation, which owns its pending and error; the widget keeps only the local spinner flag around it. Move the flag into the mutation state in the CAT156 migration.
      final result = await HostOrganizerEditController.updateMediaMutation.run(
        ref,
        (_) => update(),
      );
      // A photo kept to send again says so itself.
      if (result.hasFailures && mounted && !keepFailures) {
        final problem = context.l10n.hostOrganizerPagePhotoFailed;
        setState(() => logo ? _logoProblem = problem : _mediaProblem = problem);
        // provider-graph: ownership-widget-async:_PageEditScreenState._runMedia:await:hostOrganizerEditControllerProvider.discardOrganizerMedia watch CAT156 -- Discarding unsaved media after a failed save is cleanup through the organizer edit controller; the widget publishes only its local spinner flag. Move the flag into the mutation state in the CAT156 migration.
        await ref
            .read(hostOrganizerEditControllerProvider)
            .discardOrganizerMedia(
              photoInputs: result.photoInputs ?? const [],
              logo: result.logo,
            );
      }
      return result;
    } on Object catch (error) {
      _sayMedia(writeFailure(error), logo: logo);
      return null;
    } finally {
      if (mounted) {
        setState(() {
          _mediaPending = false;
          _logoPending = false;
          _photoPending = null;
        });
      }
    }
  }
}

/// What a host picked for one photo.
enum _PhotoAction { cover, earlier, later, remove }

/// What a host picked for the logo.
enum _LogoAction { change, remove }
