import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

const double _tileWidth = 168;
const double _tileHeight = 224;
const String _photo = 'assets/branding/catch_icon.png';

void _noop() {}

Widget _tile(CatchPhotoTile tile) =>
    SizedBox(width: _tileWidth, height: _tileHeight, child: tile);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchPhotoTile,
  path: '[Core primitives]/Media',
)
Widget catchPhotoTileContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchPhotoTile',
    contractId: 'catch.photo_tile',
    states: const [
      'empty',
      'disabled',
      'uploading',
      'photo',
      'photo-uploading',
      'reorder-target',
    ],
    children: [
      WidgetbookContractStateCard(
        label: 'empty',
        child: _tile(
          const CatchPhotoTile(label: 'Add photo 2', onPress: _noop),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'disabled',
        child: _tile(const CatchPhotoTile(label: 'Photo slot 6 unavailable')),
      ),
      WidgetbookContractStateCard(
        label: 'uploading',
        child: _tile(
          const CatchPhotoTile(
            label: 'Photo 3 uploading',
            loading: true,
            onPress: _noop,
            placeholderLabel: 'PHOTO 03',
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'photo',
        child: _tile(
          const CatchPhotoTile(
            label: 'Edit photo 1',
            photoUrl: _photo,
            onPress: _noop,
            badge: 'MAIN',
            caption: 'My Sunday long run',
            onDelete: _noop,
            deleteLabel: 'Delete photo 1',
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'photo-uploading',
        child: _tile(
          const CatchPhotoTile(
            label: 'Photo 1 uploading',
            photoUrl: _photo,
            loading: true,
            onPress: _noop,
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'reorder-target',
        child: _tile(
          const CatchPhotoTile(
            label: 'Edit photo 2',
            photoUrl: _photo,
            onPress: _noop,
            reorderTarget: true,
          ),
        ),
      ),
    ],
  );
}
