import 'dart:async';
import 'dart:math';

import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_host_app/programs/planner/program_photos_body.dart';
import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/data/program_asset_upload.dart';
import 'package:catch_programmes/data/program_photo_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_photo_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _random = Random.secure();

/// Photos (RbProgPhotos), from `listProgramPhotos`. A tile opens its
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

  /// The albums of the last read, so opening one keeps the page.
  List<ProgramPhotoAlbum>? _albums;

  Future<void> _add() async {
    final l10n = context.l10n;
    final functionId = _functionId;
    // The photo is registered even if the screen closes during the upload.
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _uploading = true);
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
    setState(() => _uploading = false);
    if (!ok) {
      showCatchNotice(
        context,
        l10n.hostProgramPhotosFailed,
        tone: CatchNoticeTone.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(programPhotosViewProvider(widget.programId, _functionId)),
    );
    final photos = read.value?.value;
    if (photos != null) _albums = photos.albums;
    final program = ref
        .watch(hostProgramControllerProvider(widget.programId))
        .program;
    return CatchRoot(
      format: ref.watch(hostProgramFormatProvider(widget.programId)),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-photos-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          title: l10n.hostProgramPhotosTitle,
        ),
        body: HostProgramPhotosBody(
          status: hostProgramStatusOf(read),
          error: read.error,
          photos: photos,
          functionId: _functionId,
          albums: _albums,
          onAddFunction:
              program == null || program.status == ProgramStatus.archived
              ? null
              : () => unawaited(
                  editHostProgramFunction(context, program: program),
                ),
          now: ref.watch(appClockProvider).now(),
          uploading: _uploading,
          onAlbum: (functionId) => setState(
            () => _functionId = _functionId == functionId ? null : functionId,
          ),
          onAdd: () => unawaited(_add()),
          // The two listeners as well: signing again reads what they failed
          // with.
          onRetry: () {
            ref
              ..invalidate(programPhotoRowsStreamProvider(widget.programId))
              ..invalidate(
                programPhotoFunctionsStreamProvider(widget.programId),
              )
              ..invalidate(
                programPhotosViewProvider(widget.programId, _functionId),
              );
          },
        ),
      ),
    );
  }
}
