import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

const double _tileWidth = 168;
const double _tileHeight = 224;

/// The golden runner precaches this fixture, so the photo states draw it.
const String _photo = 'assets/fixtures/club_hero_portrait.jpg';

void _noop() {}

Widget _tile(CatchMediaTile tile) =>
    SizedBox(width: _tileWidth, height: _tileHeight, child: tile);

Widget _foot(Widget banner) =>
    Positioned(left: 0, right: 0, bottom: 0, child: banner);

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMediaTile,
  path: '[Core primitives]/Media',
)
Widget catchMediaTileContractStates(BuildContext context) {
  return WidgetbookContractFrame(
    title: 'CatchMediaTile',
    contractId: 'catch.photo_grid_tile.media_tile',
    states: const ['photo', 'uploading', 'failed', 'add'],
    children: [
      WidgetbookContractStateCard(
        label: 'photo',
        child: _tile(
          const CatchMediaTile(children: [CatchNetworkImage(_photo)]),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'uploading',
        child: _tile(
          CatchMediaTile(
            children: [
              const CatchNetworkImage(_photo),
              _foot(
                const CatchMediaStatusBanner(
                  label: 'Uploading 40%',
                  busy: true,
                ),
              ),
            ],
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'failed',
        child: _tile(
          CatchMediaTile(
            children: [
              const CatchNetworkImage(_photo),
              _foot(
                const CatchMediaStatusBanner(
                  label: 'Upload failed · Retry',
                  failed: true,
                  onPress: _noop,
                ),
              ),
            ],
          ),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'add',
        child: _tile(
          const CatchMediaTile(
            onPress: _noop,
            children: [
              Center(
                child: CatchText(
                  'Add photos',
                  variant: CatchTextVariant.bodyInput,
                  tone: CatchTextTone.secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Contract states',
  type: CatchMediaStatusBanner,
  path: '[Core primitives]/Media',
)
Widget catchMediaStatusBannerContractStates(BuildContext context) {
  Widget banner(CatchMediaStatusBanner banner) =>
      SizedBox(width: _tileWidth, child: banner);

  return WidgetbookContractFrame(
    title: 'CatchMediaStatusBanner',
    contractId: 'catch.photo_grid_tile.media_status_banner',
    states: const ['queued', 'uploading', 'failed-retry'],
    children: [
      WidgetbookContractStateCard(
        label: 'queued',
        child: banner(const CatchMediaStatusBanner(label: 'Waiting to upload')),
      ),
      WidgetbookContractStateCard(
        label: 'uploading',
        child: banner(
          const CatchMediaStatusBanner(label: 'Uploading 40%', busy: true),
        ),
      ),
      WidgetbookContractStateCard(
        label: 'failed-retry',
        child: banner(
          const CatchMediaStatusBanner(
            label: 'Upload failed · Retry',
            failed: true,
            onPress: _noop,
          ),
        ),
      ),
    ],
  );
}
