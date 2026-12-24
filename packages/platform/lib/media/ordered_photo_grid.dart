import 'dart:math' as math;

import 'package:catch_platform/media/ordered_photo_picker.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';

/// Every photo in order as an equal square, the first marked as the cover,
/// then one add card of the same size until [maxPhotos] is reached.
///
/// The squares are as many to a row as the width takes without squeezing the
/// add card's words, so large text has fewer and larger ones. Use
/// [OrderedPhotoPicker] where photos are also removed or reordered.
class OrderedPhotoGrid extends StatelessWidget {
  const OrderedPhotoGrid({
    super.key,
    required this.photos,
    required this.addLabel,
    required this.onAdd,
    this.addKey,
    this.contract,
    this.maxPhotos,
    this.showAdd = true,
  });

  final List<OrderedPhotoPreview> photos;
  final String addLabel;

  /// Null draws the add card disabled.
  final VoidCallback? onAdd;
  final Key? addKey;

  /// The schema constraint of the photo list the add card adds to.
  final CatchContractFieldConstraints? contract;

  /// The photo limit, or null for none, as [OrderedPhotoPicker.maxPhotos].
  final int? maxPhotos;

  /// False leaves the add card out, for photos that cannot change here.
  final bool showAdd;

  @override
  Widget build(BuildContext context) {
    final limit = maxPhotos;
    final tiles = <Widget>[
      for (final (index, photo) in photos.indexed)
        OrderedPhotoTile(
          key: ValueKey<String>('ordered_photo_grid_${photo.id}'),
          photo: photo,
          index: index,
          canReorder: false,
          showCoverBadge: index == 0,
          showReorderHandle: false,
        ),
      if (showAdd && (limit == null || photos.length < limit))
        CatchChoiceTile(
          key: addKey,
          variant: CatchChoiceTileVariant.add,
          title: addLabel,
          contract: contract,
          onTap: onAdd,
        ),
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = CatchStackGap.g8;
        final space = gap.resolve(CatchRootScope.sizeClassOf(context));
        final columns = math.max(
          1,
          (constraints.maxWidth + space) ~/
              (CatchChoiceTile.addExtentOf(context) + space),
        );
        return CatchStack(
          gap: gap,
          children: [
            for (final row in tiles.slices(columns))
              CatchStack(
                direction: CatchStackDirection.row,
                gap: gap,
                equal: true,
                grid: true,
                children: [
                  for (final tile in row)
                    AspectRatio(
                      aspectRatio: CatchAspectRatio.square,
                      child: tile,
                    ),
                  // Empty places keep the last row's squares the same size.
                  for (var i = row.length; i < columns; i++)
                    const SizedBox.shrink(),
                ],
              ),
          ],
        );
      },
    );
  }
}
