import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/media/ordered_photo_grid.dart';
import 'package:catch_platform/media/ordered_photo_picker.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// An event's photos and the card that adds more. They can be picked from the
/// first moment: before the event exists they wait here, and they are sent
/// once it does.
class CreatePhotosSection extends StatelessWidget {
  const CreatePhotosSection({
    super.key,
    required this.state,
    required this.onAdd,
    required this.onPhoto,
    required this.onRetry,
    this.maxPhotos,
  });

  final CreateFlowState state;
  final VoidCallback onAdd;

  /// The options of the photo with this id; null leaves photos untappable.
  final ValueChanged<String>? onPhoto;
  final VoidCallback? onRetry;

  /// The most photos an event takes, after which the add card goes. Null
  /// reads the event contract, which sets no limit today.
  final int? maxPhotos;

  static const _contract = CatchContractConstraints
      .updatePrivateEventDetailsCallablePayloadDetailsEventPhotos;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final edit = state.edit;
    // No event yet: photos are picked and kept on the phone.
    final waiting = edit == null && state.eventId == null;
    final open = (waiting || state.canAddPhotos) && !state.uploadingPhotos;
    final onPhoto = open ? this.onPhoto : null;
    return CatchControlField(
      label: l10n.hostCreatePhotos,
      optional: true,
      help: edit == null && state.photoUrls.isEmpty
          ? l10n.hostCreatePhotosHelp
          : null,
      child: CatchStack(
        children: [
          OrderedPhotoGrid(
            photos: [
              for (final url in state.photoUrls)
                OrderedPhotoPreview(id: url, imageUrl: url),
              for (final photo in state.pickedPhotos)
                OrderedPhotoPreview(
                  id: photo.id,
                  bytes: photo.bytes,
                  status: state.uploadingPhotos
                      ? OrderedPhotoStatus.uploading
                      : OrderedPhotoStatus.ready,
                ),
            ],
            maxPhotos: maxPhotos ?? _contract.maxItems,
            addLabel: l10n.hostCreateAddPhoto,
            addKey: const ValueKey<String>('create-add-photo'),
            contract: _contract,
            // A cancelled event shows its photos and takes no more.
            showAdd: !(edit?.cancelled ?? false),
            onAdd: open ? onAdd : null,
            onPhoto: onPhoto == null ? null : (photo) => onPhoto(photo.id),
          ),
          if (CreatePhotosRetryRow.isNeeded(state))
            CreatePhotosRetryRow(state: state, onRetry: onRetry),
          if (state.photoError case final error?)
            CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        ],
      ),
    );
  }
}

/// The photos, or the photo change, that did not go through, with Retry.
/// Nothing when all did.
class CreatePhotosRetryRow extends StatelessWidget {
  const CreatePhotosRetryRow({
    super.key,
    required this.state,
    required this.onRetry,
  });

  final CreateFlowState state;
  final VoidCallback? onRetry;

  /// Whether there is something to send again.
  static bool isNeeded(CreateFlowState state) =>
      state.photosNotAdded > 0 || state.photoChangeUnsaved;

  @override
  Widget build(BuildContext context) {
    if (!isNeeded(state)) return const SizedBox.shrink();
    final missing = state.photosNotAdded;
    return CatchNotice.inline(
      key: const ValueKey<String>('create-photos-retry'),
      tone: CatchNoticeTone.danger,
      body: missing > 0
          ? context.l10n.hostCreatePhotosNotAdded(count: missing)
          : context.l10n.hostCreatePhotoChangeNotSaved,
      actions: [
        CatchNoticeAction(
          label: context.l10n.coreOrderedPhotoPickerActionRetry,
          onPressed: onRetry,
        ),
      ],
    );
  }
}
