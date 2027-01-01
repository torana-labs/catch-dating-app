import 'package:catch_consumer_app/profile/shared/photo_grid.dart';
import 'package:catch_consumer_app/profile/shared/photo_grid_keys.dart';
import 'package:catch_consumer_app/profile/shared/photo_slot_tile.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/domain/profile_photo.dart';
import 'package:catch_profiles/domain/profile_photo_policy.dart';
import 'package:catch_profiles/domain/profile_prompts.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  ProfilePhoto photo(int position) => ProfilePhoto.uploaded(
    position: position,
    url: 'https://img.example/$position.jpg',
    storagePath: 'users/runner-1/photos/${position}_test.jpg',
    now: DateTime(2026, 5, 17),
  );

  testWidgets('only active, non-loading photo slots are tappable', (
    tester,
  ) async {
    final tappedSlots = <int>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: PhotoGrid(
            profilePhotos: const [],
            loadingIndices: const {0},
            onSlotTapped: tappedSlots.add,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(PhotoGridKeys.slot(0)));
    await tester.tap(find.byKey(PhotoGridKeys.slot(1)));
    await tester.pump();

    expect(tappedSlots, isEmpty);
    expect(find.bySemanticsLabel('Photo 1 uploading'), findsOneWidget);
    expect(find.text('Photo 01'), findsOneWidget);
    expect(find.bySemanticsLabel('You can’t add photo 2 yet'), findsOneWidget);
  });

  testWidgets('the next empty photo slot adds a photo', (tester) async {
    final tappedSlots = <int>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: PhotoGrid(
            profilePhotos: const [],
            onSlotTapped: tappedSlots.add,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(PhotoGridKeys.slot(0)));
    await tester.pump();

    expect(tappedSlots, [0]);
    expect(find.bySemanticsLabel('Add photo 1'), findsOneWidget);
  });

  testWidgets('filled slots expose delete affordances when enabled', (
    tester,
  ) async {
    final deletedSlots = <int>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: PhotoGrid(
            profilePhotos: [photo(0), photo(1)],
            onSlotTapped: (_) {},
            onDeletePhoto: deletedSlots.add,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(PhotoGridKeys.delete(1)));
    await tester.pump();

    expect(deletedSlots, [1]);
    expect(find.bySemanticsLabel('Edit photo 1'), findsOneWidget);
    expect(find.byType(CatchGradedImage), findsNWidgets(2));
    expect(find.text('Main'), findsOneWidget);
  });

  testWidgets("a photo's prompt is said and not cut off on the photo", (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: 120,
            height: 160,
            child: PhotoSlotTile(
              index: 0,
              url: 'https://example.com/photo.jpg',
              isLoading: false,
              isActive: true,
              onTap: () {},
              prompt: const PhotoPromptAnswer(
                photoIndex: 0,
                promptId: 'made_up',
                prompt: 'My favourite spot in the city',
              ),
            ),
          ),
        ),
      ),
    );

    expect(
      find.bySemanticsLabel('Edit photo 1 · My favourite spot in the city'),
      findsOneWidget,
    );
    expect(find.textContaining('favourite'), findsNothing);
  });

  testWidgets('main label can be hidden for embedded photo grids', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: PhotoGrid(
            profilePhotos: [photo(0)],
            onSlotTapped: (_) {},
            mainLabel: '',
          ),
        ),
      ),
    );

    expect(find.byType(CatchGradedImage), findsOneWidget);
    expect(find.text('Main'), findsNothing);
  });

  testWidgets('embedded grid ignores ambient bottom safe-area padding', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(bottom: 34),
          ),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 350,
                child: PhotoGrid(profilePhotos: const [], onSlotTapped: (_) {}),
              ),
            ),
          ),
        ),
      ),
    );

    final gridBottom = tester.getBottomLeft(find.byType(PhotoGrid)).dy;
    final finalSlotBottom = tester
        .getBottomLeft(
          find.byKey(PhotoGridKeys.slot(maximumProfilePhotoCount - 1)),
        )
        .dy;

    expect(gridBottom, closeTo(finalSlotBottom, 0.01));
  });
}
