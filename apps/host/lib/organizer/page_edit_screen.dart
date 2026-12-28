import 'dart:async';

import 'package:catch_host_app/organizer/edit/host_organizer_edit_controller.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/page_edit_body.dart';
import 'package:catch_host_app/organizer/page_edit_preview.dart';
import 'package:catch_host_app/organizer/page_edit_state.dart';
import 'package:catch_host_app/organizer/page_note_screen.dart';
import 'package:catch_host_app/organizer/page_notes_controller.dart';
import 'package:catch_host_app/organizer/page_proof_sheet.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_page_proof_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Your page: the logo, photos, fields and kinds of night the public page
/// shows. It keeps the typed draft until Save changes sends it through the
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

class _PageEditScreenState extends ConsumerState<OrganizerPageEditScreen> {
  PageEditDraft? _draft;
  String? _draftFor;
  int _revision = 0;
  bool _mediaPending = false;

  /// Photos picked but not yet on the page, by id: the latest input to send
  /// (already uploaded once it has been) and its upload state.
  final Map<String, ({HostOrganizerMediaInput input, ImageUploadJobState job})>
  _uploads = {};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = ref.watch(
      hostOrganizerScopeProvider(organizerId: widget.initialOrganizerId),
    );
    final scope = read.scope;
    final organizer = scope?.organizer;
    final saving = ref
        .watch(HostOrganizerEditController.updateOrganizerMutation)
        .isPending;
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        HostOrganizerEditController.updateOrganizerMutation,
        HostOrganizerEditController.updateMediaMutation,
        OrganizerPageNotesController.changeMutation,
      ],
      errorContext: AppErrorContext.organizer,
    );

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
        _draft = PageEditDraft.of(organizer);
        _revision += 1;
      }
      final pageUri = organizerPageUri(organizer);
      state = OrganizerPageEditState(
        organizer: organizer,
        draft: _draft!,
        revision: _revision,
        isOwner: scope.isOwner,
        saving: saving,
        mediaPending: _mediaPending,
        notePending: ref
            .watch(OrganizerPageNotesController.changeMutation)
            .isPending,
        pageLink: pageUri == null ? null : organizerPageLink(pageUri),
        uploads: [
          for (final MapEntry(:key, :value) in _uploads.entries)
            PageEditUpload(id: key, job: value.job),
        ],
      );
      body = OrganizerPageEditBody(
        state: state,
        onField: (field, value) => setState(() {
          _draft = switch (field) {
            PageEditField.name => _draft!.copyWith(name: value),
            PageEditField.about => _draft!.copyWith(about: value),
            PageEditField.area => _draft!.copyWith(area: value),
            PageEditField.instagram => _draft!.copyWith(instagram: value),
            PageEditField.phone => _draft!.copyWith(phone: value),
            PageEditField.email => _draft!.copyWith(email: value),
          };
        }),
        onType: (type) => setState(() => _draft = _draft!.copyWith(type: type)),
        onCity: (city) => setState(() => _draft = _draft!.copyWith(city: city)),
        onFormat: (format) => setState(() => _draft = _draft!.toggle(format)),
        onListed: (listed) =>
            setState(() => _draft = _draft!.copyWith(listed: listed)),
        onChangeLogo: () => unawaited(_changeLogo(organizer)),
        onAddPhotos: () => unawaited(_addPhotos(organizer)),
        onPhoto: (index) => unawaited(_photoOptions(organizer, index)),
        onRetryUpload: (_) => unawaited(_sendUploads(organizer)),
        onDropUpload: (id) => unawaited(_dropUpload(id)),
        onAddNote: () => unawaited(_addNote(organizer)),
        onNote: (note) => unawaited(_noteOptions(organizer, note)),
        onRemoveLogo: organizer.logoPhotoUrl == null
            ? null
            : () => unawaited(_removeLogo(organizer)),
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
                title: l10n.hostOrganizerPageTitle,
                kicker: shown?.pageLink,
                back: CatchTopBarBack(
                  label: l10n.hostOrganizerBack,
                  onPressed: () => _close(organizer),
                ),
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
                      primary: CatchDockAction(
                        label: l10n.hostOrganizerPageSave,
                        loading: saving,
                        onPressed: dirty && shown.draft.valid && !saving
                            ? () => unawaited(_save(shown))
                            : null,
                      ),
                      secondary: CatchDockAction(
                        label: l10n.hostOrganizerPageDiscard,
                        onPressed: dirty && !saving ? _discard : null,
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

  void _close(Organizer? organizer) => context.goNamed(
    Routes.hostOrganizerScreen.name,
    queryParameters: {'organizerId': ?organizer?.id},
  );

  void _discard() => setState(() {
    _draftFor = null;
    _draft = null;
  });

  Future<void> _save(OrganizerPageEditState state) async {
    final patch = state.draft.patchFor(state.organizer, isOwner: state.isOwner);
    if (patch.isEmpty) return;
    var proofNeeded = false;
    try {
      await HostOrganizerEditController.updateOrganizerMutation.run(ref, (
        tx,
      ) async {
        try {
          await tx
              .get(hostOrganizerEditControllerProvider)
              .updateOrganizer(organizerId: state.organizer.id, patch: patch);
        } on Object catch (error) {
          // The page needs one more step, which is not a failure to show.
          if (!isOrganizerProofNeeded(error)) rethrow;
          proofNeeded = true;
        }
      });
    } on Object {
      // The mutation listener shows the error; the draft stays to retry.
      return;
    }
    if (!mounted) return;
    if (proofNeeded) return _proveThenSave(state);
    showCatchNotice(context, context.l10n.hostOrganizerPageSaved);
    _close(state.organizer);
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
  Future<T?> _picked<T>(Future<T> pick) async {
    try {
      return await pick;
    } on Object catch (error) {
      if (mounted) showCatchNoticeError(context, error);
      return null;
    }
  }

  Future<void> _changeLogo(Organizer organizer) async {
    final actions = ref.read(hostOrganizerEditControllerProvider);
    final logo = await _picked(actions.pickOrganizerLogo());
    if (logo == null || !mounted) return;
    await _runMedia(
      () => actions.updateOrganizerMedia(organizer: organizer, logo: logo),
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
    if (result == null || !mounted) return;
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
    setState(() => _uploads.remove(id));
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
      builder: (context) => CatchSheet.standard(
        title: l10n.coreOrderedPhotoPickerActionPhotoOptions,
        child: CatchStack(
          gap: CatchStackGap.none,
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
                onSelected: (value, _) => Navigator.of(context).pop(value),
              ),
          ],
        ),
      ),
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
    );
  }

  Future<void> _addNote(Organizer organizer) async {
    final added = await Navigator.of(context).push<bool>(
      // page-route: in-place -- tells this editor when the note is added, so
      // it has no link of its own.
      MaterialPageRoute<bool>(
        builder: (_) => OrganizerPageNoteScreen(organizerId: organizer.id),
      ),
    );
    if ((added ?? false) && mounted) {
      showCatchNotice(
        context,
        context.l10n.hostOrganizerPageNoteAdded,
        tone: CatchNoticeTone.success,
      );
    }
  }

  /// Pins a note, unpins it or takes it off the page.
  Future<void> _noteOptions(Organizer organizer, OrganizerNote note) async {
    final l10n = context.l10n;
    final action = await showCatchBottomSheet<_NoteAction>(
      context: context,
      builder: (context) => CatchSheet.standard(
        title: l10n.hostOrganizerPageNoteOptions,
        child: CatchStack(
          gap: CatchStackGap.none,
          children: [
            for (final (action, label) in [
              if (note.pinned)
                (_NoteAction.unpin, l10n.hostOrganizerPageNoteUnpin)
              else
                (_NoteAction.pin, l10n.hostOrganizerPageNotePinAction),
              (_NoteAction.remove, l10n.hostOrganizerPageNoteRemove),
            ])
              CatchMenuRow<_NoteAction>.sheet(
                key: ValueKey<String>('page-edit-note-${action.name}'),
                item: CatchMenuItem<_NoteAction>(
                  value: action,
                  label: label,
                  danger: action == _NoteAction.remove,
                ),
                onSelected: (value, _) => Navigator.of(context).pop(value),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    try {
      await OrganizerPageNotesController.changeMutation.run(ref, (tx) {
        final notes = tx.get(organizerPageNotesControllerProvider.notifier);
        return action == _NoteAction.remove
            ? notes.remove(organizerId: organizer.id, noteId: note.id)
            : notes.pin(
                organizerId: organizer.id,
                noteId: note.id,
                pinned: action == _NoteAction.pin,
              );
      });
    } on Object {
      // The mutation listener shows the error.
    }
  }

  Future<void> _removeLogo(Organizer organizer) async => _runMedia(
    () => ref
        .read(hostOrganizerEditControllerProvider)
        .updateOrganizerMedia(organizer: organizer, removeLogo: true),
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
    );
  }

  List<HostOrganizerMediaInput> _existingPhotos(Organizer organizer) => [
    for (final photo in [
      ...organizer.organizerPhotos,
    ]..sort((a, b) => a.position.compareTo(b.position)))
      HostExistingOrganizerPhotoInput(photo),
  ];

  /// Runs one media update. A failed upload is said once; it is discarded,
  /// unless [keepFailures] leaves it for the caller to offer Retry.
  Future<HostOrganizerMediaSaveResult?> _runMedia(
    Future<HostOrganizerMediaSaveResult> Function() update, {
    bool keepFailures = false,
  }) async {
    setState(() => _mediaPending = true);
    try {
      // provider-graph: ownership-widget-async-callback:_PageEditScreenState._runMedia:await:update watch CAT156 -- The media save runs through the organizer edit mutation, which owns its pending and error; the widget keeps only the local spinner flag around it. Move the flag into the mutation state in the CAT156 migration.
      final result = await HostOrganizerEditController.updateMediaMutation.run(
        ref,
        (_) => update(),
      );
      if (result.hasFailures && mounted) {
        showCatchNotice(context, context.l10n.hostOrganizerPagePhotoFailed);
        if (!keepFailures) {
          // provider-graph: ownership-widget-async:_PageEditScreenState._runMedia:await:hostOrganizerEditControllerProvider.discardOrganizerMedia watch CAT156 -- Discarding unsaved media after a failed save is cleanup through the organizer edit controller; the widget publishes only its local spinner flag. Move the flag into the mutation state in the CAT156 migration.
          await ref
              .read(hostOrganizerEditControllerProvider)
              .discardOrganizerMedia(
                photoInputs: result.photoInputs ?? const [],
                logo: result.logo,
              );
        }
      }
      return result;
    } on Object {
      // The mutation listener shows the error.
      return null;
    } finally {
      if (mounted) setState(() => _mediaPending = false);
    }
  }
}

/// What a host picked for one photo.
enum _PhotoAction { cover, earlier, later, remove }

/// What a host picked for one note.
enum _NoteAction { pin, unpin, remove }
