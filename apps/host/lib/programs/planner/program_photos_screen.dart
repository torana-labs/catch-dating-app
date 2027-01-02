import 'dart:async';
import 'dart:math';

import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_host_app/programs/planner/program_photos_body.dart';
import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_asset_upload.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_photo_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _random = Random.secure();

/// Photos (RbProgPhotos), from `listProgramPhotos`. A chip shows one
/// function's album; Add uploads a photo from this phone through a signed
/// policy (`createProgramAssetUpload`) and files it with
/// `upsertProgramPhoto`.
class HostProgramPhotosScreen extends ConsumerStatefulWidget {
  const HostProgramPhotosScreen({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<HostProgramPhotosScreen> createState() =>
      _HostProgramPhotosScreenState();
}

class _HostProgramPhotosScreenState
    extends ConsumerState<HostProgramPhotosScreen> {
  String? _functionId;
  bool _uploading = false;
  bool _failed = false;

  Future<void> _add() async {
    final functionId = _functionId;
    // The photo is registered even if the screen closes during the upload.
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _uploading = true;
      _failed = false;
    });
    var ok = true;
    try {
      final asset = await ref
          .read(programAssetUploaderProvider)
          .pickAndUpload(
            programId: widget.programId,
            kind: ProgramAssetKind.photo,
          );
      if (asset != null) {
        await container
            .read(hostProgramPlannerCommandsProvider.notifier)
            .upsertPhoto(
              programId: widget.programId,
              photoId: asset.assetId,
              functionId: functionId,
              expectedRevision: 0,
              requestId:
                  'photo-${DateTime.now().microsecondsSinceEpoch}-'
                  '${_random.nextInt(1 << 30)}',
            );
      }
    } on Object {
      ok = false;
    }
    // The photo list is a listener and shows the new photo itself.
    if (!mounted) return;
    setState(() {
      _uploading = false;
      _failed = !ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(programPhotosViewProvider(widget.programId, _functionId)),
    );
    // Every album is in the view of all photos, which stays while one loads.
    final albums =
        catchAsyncStateFromAsyncValue(
          ref.watch(programPhotosViewProvider(widget.programId, null)),
        ).value?.value.albums ??
        const <ProgramPhotoAlbum>[];
    final open = albums
        .where(
          (album) => _functionId != null && album.functionId == _functionId,
        )
        .firstOrNull;
    return CatchRoot(
      format: ref.watch(hostProgramFormatProvider(widget.programId)),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-photos-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          kicker: ref.watch(
            hostProgramControllerProvider(
              widget.programId,
            ).select((state) => state.program?.title),
          ),
          title: l10n.hostProgramPhotosTitle,
        ),
        body: HostProgramPhotosBody(
          status: hostProgramStatusOf(read),
          albums: albums,
          functionId: _functionId,
          photos: read.value?.value.photos ?? const [],
          onAlbum: (functionId) => setState(() => _functionId = functionId),
          onRetry: () => ref.invalidate(
            programPhotosViewProvider(widget.programId, _functionId),
          ),
        ),
        dock: CatchDock(
          header: _failed
              ? CatchNotice.inline(
                  tone: CatchNoticeTone.danger,
                  body: l10n.hostProgramPhotosFailed,
                )
              : null,
          // The albums can be looked at while a photo goes up.
          pageWaits: false,
          primary: CatchDockAction(
            key: const ValueKey<String>('host-photos-add'),
            label: l10n.hostProgramPhotosAdd,
            loading: _uploading,
            onPressed: () => unawaited(_add()),
          ),
          footer: read.hasData
              ? CatchText(
                  switch (open?.name) {
                    final name? => l10n.hostProgramPhotosFromPhoneAlbum(
                      name: name,
                    ),
                    null when albums.any((album) => album.functionId != null) =>
                      l10n.hostProgramPhotosFromPhoneAll,
                    null => l10n.hostProgramPhotosNoAlbums,
                  },
                  variant: CatchTextVariant.bodyMeta,
                  tone: CatchTextTone.secondary,
                )
              : null,
        ),
      ),
    );
  }
}
