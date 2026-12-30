import 'dart:async';
import 'dart:math';

import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_host_app/programs/planner/program_photos_body.dart';
import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/data/program_asset_upload.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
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
          photos: photos,
          now: ref.watch(appClockProvider).now(),
          uploading: _uploading,
          onAlbum: (functionId) => setState(
            () => _functionId = _functionId == functionId ? null : functionId,
          ),
          onAdd: () => unawaited(_add()),
          onRetry: () => ref.invalidate(
            programPhotosViewProvider(widget.programId, _functionId),
          ),
        ),
      ),
    );
  }
}
