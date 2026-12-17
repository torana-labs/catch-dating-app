import 'dart:typed_data';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_reorderable_grid_view/entities/reorderable_animation_config.dart';
import 'package:flutter_reorderable_grid_view/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

part 'ordered_photo_picker_actions.dart';
part 'ordered_photo_picker_models.dart';

class OrderedPhotoPicker extends StatefulWidget {
  const OrderedPhotoPicker({
    super.key,
    this.label,
    required this.photos,
    required this.onAddPhotos,
    required this.onRemovePhoto,
    required this.onReorderPhoto,
    required this.emptyActionLabel,
    required this.addActionLabel,
    this.maxPhotos,
    this.crossAxisCount = 2,
    this.childAspectRatio = CatchAspectRatio.wide16x9,
    this.showCoverBadge = false,
    this.showReorderHandle = true,
    this.onRetryPhoto,
    this.onAddPhotosInManager,
  });

  final Widget? label;
  final List<OrderedPhotoPreview> photos;
  final VoidCallback? onAddPhotos;
  final ValueChanged<int>? onRemovePhoto;
  final void Function(int fromIndex, int toIndex)? onReorderPhoto;
  final String emptyActionLabel;
  final String addActionLabel;

  /// Optional platform or contract limit. Host galleries leave this null so
  /// the editor never imposes a product-level photo cap.
  final int? maxPhotos;
  final int crossAxisCount;
  final double childAspectRatio;
  final bool showCoverBadge;
  final bool showReorderHandle;
  final ValueChanged<int>? onRetryPhoto;
  final Future<List<OrderedPhotoPreview>> Function()? onAddPhotosInManager;

  @override
  State<OrderedPhotoPicker> createState() => _OrderedPhotoPickerState();
}

class _OrderedPhotoPickerState extends State<OrderedPhotoPicker> {
  @override
  Widget build(BuildContext context) {
    final photos = widget.photos.where((photo) => photo.hasImage).toList();
    final canAdd =
        widget.onAddPhotos != null &&
        (widget.maxPhotos == null || photos.length < widget.maxPhotos!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label case final label?) ...[label, gapH8],
        if (photos.isEmpty)
          AspectRatio(
            aspectRatio: CatchAspectRatio.wide16x9,
            child: OrderedPhotoAddTile(
              label: widget.emptyActionLabel,
              onTap: widget.onAddPhotos,
            ),
          )
        else ...[
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: CatchLayout.hostMediaCoverMaxWidth,
              ),
              child: AspectRatio(
                aspectRatio: CatchAspectRatio.wide16x9,
                child: OrderedPhotoTile(
                  key: ValueKey('ordered_photo_cover_${photos.first.id}'),
                  photo: photos.first,
                  index: 0,
                  canReorder: false,
                  showCoverBadge: true,
                  showReorderHandle: false,
                  onRetry:
                      photos.first.status == OrderedPhotoStatus.failed &&
                          widget.onRetryPhoto != null
                      ? () => widget.onRetryPhoto!(0)
                      : null,
                  statusActionKey: OrderedPhotoPickerKeys.coverRetryAction,
                ),
              ),
            ),
          ),
          gapH8,
          SizedBox(
            height: CatchLayout.hostMediaThumbnailExtent,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount:
                  (photos.length > 4 ? 4 : photos.length) + (canAdd ? 1 : 0),
              separatorBuilder: (_, _) => gapW8,
              itemBuilder: (context, index) {
                final visibleCount = photos.length > 4 ? 4 : photos.length;
                if (index >= visibleCount) {
                  return SizedBox.square(
                    dimension: CatchLayout.hostMediaThumbnailExtent,
                    child: OrderedPhotoAddTile(
                      label: widget.addActionLabel,
                      onTap: widget.onAddPhotos,
                    ),
                  );
                }
                return SizedBox.square(
                  dimension: CatchLayout.hostMediaThumbnailExtent,
                  child: ExcludeSemantics(
                    child: OrderedPhotoTile(
                      key: ValueKey(
                        'ordered_photo_preview_${photos[index].id}',
                      ),
                      photo: photos[index],
                      index: index,
                      canReorder: false,
                      showCoverBadge: false,
                      showReorderHandle: false,
                      onRetry:
                          photos[index].status == OrderedPhotoStatus.failed &&
                              widget.onRetryPhoto != null
                          ? () => widget.onRetryPhoto!(index)
                          : null,
                    ),
                  ),
                );
              },
            ),
          ),
          gapH12,
          CatchButton(
            key: OrderedPhotoPickerKeys.manageAction,
            label: context.l10n.coreOrderedPhotoPickerActionManageAll(
              count: photos.length,
            ),
            leading: Icon(CatchIcons.photos),
            onPressed: () => _openManager(context, photos),
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
          ),
        ],
      ],
    );
  }
}

enum _OrderedPhotoAction { retry, setCover, moveEarlier, moveLater, remove }

/// Full-screen editor for long ordered galleries. It keeps a local mirror so
/// dozens of items can be reordered or removed without collapsing the route;
/// every operation is also forwarded to the owning draft/controller.
class OrderedPhotoManagerScreen extends StatefulWidget {
  const OrderedPhotoManagerScreen({
    super.key,
    required this.photos,
    required this.onAddPhotos,
    required this.onRemovePhoto,
    required this.onReorderPhoto,
    required this.onRetryPhoto,
    required this.canAdd,
    this.onAddPhotosInManager,
    this.photosListenable,
    this.header,
    this.footer,
    this.showDoneAction = true,
  });

  final List<OrderedPhotoPreview> photos;
  final VoidCallback? onAddPhotos;
  final ValueChanged<int>? onRemovePhoto;
  final void Function(int fromIndex, int toIndex)? onReorderPhoto;
  final ValueChanged<int>? onRetryPhoto;
  final bool canAdd;
  final Future<List<OrderedPhotoPreview>> Function()? onAddPhotosInManager;

  /// Optional caller-owned draft stream. Features with asynchronous upload
  /// state can keep the open manager synchronized with controller progress and
  /// failures while the manager retains local drag interactions.
  final ValueListenable<List<OrderedPhotoPreview>>? photosListenable;

  /// Optional feature-owned content shown above the gallery controls. This
  /// lets organizer media management include its independent logo editor
  /// without moving logo persistence into the shared ordered-gallery widget.
  final Widget? header;

  /// Optional feature-owned transaction controls docked below the gallery.
  /// Persistence remains caller-owned; the shared manager only places the
  /// dock inside the full-screen media workspace.
  final CatchDock? footer;

  /// Generic galleries close with Done. Feature-owned transactional managers
  /// can hide it when their footer owns explicit Save and Discard actions.
  final bool showDoneAction;

  @override
  State<OrderedPhotoManagerScreen> createState() =>
      _OrderedPhotoManagerScreenState();
}

class _OrderedPhotoManagerScreenState extends State<OrderedPhotoManagerScreen> {
  late List<OrderedPhotoPreview> _photos;
  int? _draggedIndex;
  bool _adding = false;

  void _setLocalState(VoidCallback callback) => setState(callback);

  @override
  void initState() {
    super.initState();
    _photos = [...widget.photos];
    widget.photosListenable?.addListener(_syncCallerPhotos);
  }

  @override
  void didUpdateWidget(covariant OrderedPhotoManagerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photos != widget.photos) _photos = [...widget.photos];
    if (oldWidget.photosListenable != widget.photosListenable) {
      oldWidget.photosListenable?.removeListener(_syncCallerPhotos);
      widget.photosListenable?.addListener(_syncCallerPhotos);
      _syncCallerPhotos();
    }
  }

  @override
  void dispose() {
    widget.photosListenable?.removeListener(_syncCallerPhotos);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A tool top bar that closes; Done joins it unless the caller's dock owns
    // the transaction.
    return CatchRoot(
      child: CatchScreen(
        key: OrderedPhotoPickerKeys.managerScreen,
        bodyScrolls: false,
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: context.l10n.coreOrderedPhotoPickerTitlePhotoManager,
          kicker: context.l10n.coreOrderedPhotoPickerSubtitlePhotoCount(
            count: _photos.length,
          ),
          back: const CatchTopBarBack(close: true),
          action: widget.showDoneAction
              ? CatchTopBarAction(
                  label: context.l10n.coreOrderedPhotoPickerActionDone,
                  onPressed: () => Navigator.of(context).pop(),
                )
              : null,
        ),
        dock: widget.footer,
        body: CatchPageBody.screen(
          variant: CatchPageBodyVariant.fixed,
          pb: CatchSpacing.screenPb,
          child: Column(
            children: [
              if (widget.header case final header?) ...[header, gapH12],
              if (_photos.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: CatchSpacing.s2),
                  child: CatchText(
                    context.l10n.coreOrderedPhotoPickerBodyCoverPhoto,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.tertiary,
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: CatchText(
                      context.l10n.coreOrderedPhotoPickerTitleGallery,
                      variant: CatchTextVariant.titleRow,
                      tone: CatchTextTone.primary,
                    ),
                  ),
                  CatchButton.text(
                    label: context.l10n.coreOrderedPhotoPickerActionAddPhotos,
                    onPressed:
                        widget.canAdd &&
                            !_adding &&
                            (widget.onAddPhotos != null ||
                                widget.onAddPhotosInManager != null)
                        ? _addPhotos
                        : null,
                    leading: Icon(CatchIcons.addPhoto, size: CatchIconSize.sm),
                  ),
                ],
              ),
              gapH8,
              Expanded(
                child: _photos.isEmpty
                    ? OrderedPhotoAddTile(
                        label:
                            context.l10n.coreOrderedPhotoPickerActionAddPhotos,
                        onTap:
                            widget.canAdd &&
                                !_adding &&
                                (widget.onAddPhotos != null ||
                                    widget.onAddPhotosInManager != null)
                            ? _addPhotos
                            : null,
                      )
                    : ReorderableBuilder<int>.builder(
                        itemCount: _photos.length,
                        animationConfig: const ReorderableAnimationConfig(
                          enableAnimations: false,
                        ),
                        enableDraggable: _canReorder,
                        onDragStarted: (index) => _draggedIndex = index,
                        onReorder: _canReorder
                            ? (reorderedListFunction) {
                                final originalOrder = List<int>.generate(
                                  _photos.length,
                                  (index) => index,
                                );
                                final reorderedOrder = reorderedListFunction(
                                  originalOrder,
                                );
                                final fromIndex = _draggedIndex;
                                _draggedIndex = null;
                                if (fromIndex == null) return;
                                final toIndex = reorderedOrder.indexOf(
                                  fromIndex,
                                );
                                _move(fromIndex, toIndex);
                              }
                            : null,
                        childBuilder: (itemBuilder) => LayoutBuilder(
                          builder: (context, constraints) {
                            final columns =
                                constraints.maxWidth >=
                                    CatchLayout.hostMediaWideGridBreakpoint
                                ? 3
                                : 2;
                            return GridView.builder(
                              padding: const EdgeInsets.only(
                                bottom: CatchSpacing.s8,
                              ),
                              itemCount: _photos.length,
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    mainAxisSpacing: CatchSpacing.s2,
                                    crossAxisSpacing: CatchSpacing.s2,
                                    childAspectRatio: CatchAspectRatio.wide16x9,
                                  ),
                              itemBuilder: (context, index) {
                                final photo = _photos[index];
                                final actionItems = <CatchActionMenuItem<_OrderedPhotoAction>>[
                                  if (photo.status ==
                                          OrderedPhotoStatus.failed &&
                                      widget.onRetryPhoto != null)
                                    CatchActionMenuItem(
                                      value: _OrderedPhotoAction.retry,
                                      label: context
                                          .l10n
                                          .coreOrderedPhotoPickerActionRetry,
                                      icon: CatchIcons.refresh,
                                    ),
                                  if (index != 0 && _canReorder)
                                    CatchActionMenuItem(
                                      value: _OrderedPhotoAction.setCover,
                                      label: context
                                          .l10n
                                          .coreOrderedPhotoPickerActionSetAsCover,
                                      icon: CatchIcons.rating,
                                    ),
                                  if (index > 0 && _canReorder)
                                    CatchActionMenuItem(
                                      value: _OrderedPhotoAction.moveEarlier,
                                      label: context
                                          .l10n
                                          .coreOrderedPhotoPickerActionMoveEarlier,
                                      icon: CatchIcons.back,
                                    ),
                                  if (index < _photos.length - 1 && _canReorder)
                                    CatchActionMenuItem(
                                      value: _OrderedPhotoAction.moveLater,
                                      label: context
                                          .l10n
                                          .coreOrderedPhotoPickerActionMoveLater,
                                      icon: CatchIcons.forward,
                                    ),
                                  if (widget.onRemovePhoto != null)
                                    CatchActionMenuItem(
                                      value: _OrderedPhotoAction.remove,
                                      label: context
                                          .l10n
                                          .coreOrderedPhotoPickerActionRemove,
                                      icon: CatchIcons.delete,
                                      isDestructive: true,
                                    ),
                                ];
                                return itemBuilder(
                                  OrderedPhotoTile(
                                    key: ValueKey(photo.id),
                                    photo: photo,
                                    index: index,
                                    canReorder: _canReorder,
                                    showCoverBadge: index == 0,
                                    showReorderHandle: _canReorder,
                                    onRetry:
                                        photo.status ==
                                            OrderedPhotoStatus.failed
                                        ? () => _retry(index)
                                        : null,
                                    statusActionKey:
                                        OrderedPhotoPickerKeys.managerRetryAction(
                                          index,
                                        ),
                                    actionMenu: actionItems.isEmpty
                                        ? null
                                        : CatchActionMenu<_OrderedPhotoAction>(
                                            key:
                                                OrderedPhotoPickerKeys.setCoverAction(
                                                  index,
                                                ),
                                            tooltip: context
                                                .l10n
                                                .coreOrderedPhotoPickerActionPhotoOptions,
                                            items: actionItems,
                                            onSelected: (action) {
                                              switch (action) {
                                                case _OrderedPhotoAction.retry:
                                                  _retry(index);
                                                  break;
                                                case _OrderedPhotoAction
                                                    .setCover:
                                                  _move(index, 0);
                                                  break;
                                                case _OrderedPhotoAction
                                                    .moveEarlier:
                                                  _move(index, index - 1);
                                                  break;
                                                case _OrderedPhotoAction
                                                    .moveLater:
                                                  _move(index, index + 1);
                                                  break;
                                                case _OrderedPhotoAction.remove:
                                                  _remove(index);
                                                  break;
                                              }
                                            },
                                          ),
                                  ),
                                  index,
                                );
                              },
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OrderedPhotoTile extends StatelessWidget {
  const OrderedPhotoTile({
    super.key,
    required this.photo,
    required this.index,
    required this.canReorder,
    required this.showCoverBadge,
    required this.showReorderHandle,
    this.onRemove,
    this.actionMenu,
    this.onRetry,
    this.statusActionKey,
  });

  final OrderedPhotoPreview photo;
  final int index;
  final bool canReorder;
  final bool showCoverBadge;
  final bool showReorderHandle;
  final VoidCallback? onRemove;
  final Widget? actionMenu;
  final VoidCallback? onRetry;
  final Key? statusActionKey;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    final failed = photo.status == OrderedPhotoStatus.failed;
    final activelyUploading = photo.status == OrderedPhotoStatus.uploading;
    final percent = photo.progress == null
        ? null
        : (photo.progress!.clamp(0, 1) * 100).round();
    final statusLabel = failed
        ? photo.error == null
              ? context.l10n.coreOrderedPhotoPickerStatusUploadFailed
              : appErrorMessage(photo.error!, l10n: context.l10n)
        : photo.status == OrderedPhotoStatus.queued
        ? context.l10n.coreOrderedPhotoPickerStatusQueued
        : percent == null
        ? context.l10n.coreOrderedPhotoPickerStatusUploading
        : context.l10n.coreOrderedPhotoPickerStatusUploadingProgress(
            percent: percent,
          );
    final retryLabel = context.l10n.coreOrderedPhotoPickerActionRetry;

    return Semantics(
      image: true,
      label: context.l10n.coreOrderedPhotoPickerLabelPhotoValue1(
        value1: index + 1,
      ),
      child: Tooltip(
        message: context.l10n.coreOrderedPhotoPickerMessagePhotoValue1(
          value1: index + 1,
        ),
        excludeFromSemantics: true,
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        child: ClipRRect(
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderRadius: BorderRadius.circular(CatchRadius.md),
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          child: Material(
            color: t.tile,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (photo.bytes != null)
                  // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                  Image.memory(photo.bytes!, fit: BoxFit.cover)
                else
                  CatchNetworkImage(
                    photo.imageUrl!,
                    errorBuilder: (_, _, _) => CatchImageFallbackSurface(
                      backgroundColor: t.tile,
                      icon: CatchIcons.imageError,
                      iconColor: t.ink2,
                      iconSize: CatchIconSize.tile,
                    ),
                  ),
                if (onRemove != null)
                  Positioned(
                    top: CatchSpacing.s1,
                    right: CatchSpacing.s1,
                    child: Tooltip(
                      message: context.l10n
                          .coreOrderedPhotoPickerMessageRemovePhotoValue1(
                            value1: index + 1,
                          ),
                      child: CatchIconAction(
                        key: OrderedPhotoPickerKeys.removeAction(index),
                        variant: CatchIconActionVariant.plain,
                        size: CatchLayout.photoSlotDeleteExtent,
                        backgroundColor: t.surface.withValues(
                          alpha: CatchOpacity.photoSlotDeleteChrome,
                        ),
                        onPressed: onRemove,
                        child: Icon(
                          CatchIcons.close,
                          size: CatchIconSize.sm,
                          color: t.ink,
                        ),
                      ),
                    ),
                  ),
                if (actionMenu != null)
                  // The menu's bordered trigger paints its own fill at the
                  // button corner; a circular clip here cut its corners away
                  // once buttons became rectangles (#2750).
                  Positioned(
                    top: CatchSpacing.s1,
                    right: CatchSpacing.s1,
                    child: actionMenu!,
                  ),
                if (showCoverBadge)
                  Positioned(
                    top: CatchSpacing.s1,
                    left: CatchSpacing.s1,
                    child: CatchBadge.solid(
                      label: context.l10n.coreOrderedPhotoPickerTextCover,
                    ),
                  ),
                if (canReorder &&
                    showReorderHandle &&
                    photo.status == OrderedPhotoStatus.ready)
                  Positioned(
                    bottom: CatchSpacing.s1,
                    right: CatchSpacing.s1,
                    child: CatchIconTile(
                      icon: CatchIcons.dragHandle,
                      iconColor: t.ink,
                      backgroundColor: t.surface.withValues(
                        alpha: CatchOpacity.imageEditControlFill,
                      ),
                      borderColor: Colors.transparent,
                      size: CatchIconSize.row,
                      iconSize: CatchIconSize.sm,
                      radius: CatchRadius.pill,
                    ),
                  ),
                if (photo.status != OrderedPhotoStatus.ready)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Semantics(
                      key: statusActionKey,
                      button: failed && onRetry != null,
                      label: failed && onRetry != null
                          ? '$statusLabel. $retryLabel'
                          : statusLabel,
                      child:
                          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                          Material(
                            color: (failed ? t.danger : t.ink).withValues(
                              alpha: CatchOpacity.hostMediaStatusScrim,
                            ),
                            // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                            child: InkWell(
                              onTap: failed ? onRetry : null,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: CatchSpacing.s2,
                                  vertical: CatchSpacing.micro6,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (activelyUploading) ...[
                                      SizedBox.square(
                                        dimension: CatchIconSize.xs,
                                        child: CatchLoadingIndicator(
                                          color: t.surface,
                                        ),
                                      ),
                                      gapW6,
                                    ],
                                    Flexible(
                                      child: CatchMetadataText(
                                        failed && onRetry != null
                                            ? '$statusLabel · $retryLabel'
                                            : statusLabel,
                                        color: t.surface,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class OrderedPhotoAddTile extends StatelessWidget {
  const OrderedPhotoAddTile({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);

    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
        child: ClipRRect(
          key: OrderedPhotoPickerKeys.addAction(label),
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          borderRadius: BorderRadius.circular(CatchRadius.md),
          // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
          child: Material(
            color: t.tile,
            child:
                // ignore: catch_ui_lints/catch_no_raw_surface_shell -- D18 drawing debt until this moves onto a library component (CAT-227)
                InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: CatchInsets.contentDense,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final textScale = MediaQuery.textScalerOf(
                          context,
                        ).scale(1);
                        final showLabel =
                            constraints.maxHeight >= 96 && textScale < 1.4;
                        return ExcludeSemantics(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CatchIcons.addPhoto,
                                size: CatchIconSize.hero,
                                color: t.ink2,
                              ),
                              if (showLabel) ...[
                                gapH8,
                                CatchText(
                                  label,
                                  variant: CatchTextVariant.bodyInput,
                                  tone: CatchTextTone.secondary,
                                  align: TextAlign.center,
                                  maxLines: 2,
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
          ),
        ),
      ),
    );
  }
}
