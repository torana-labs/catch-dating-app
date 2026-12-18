import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/pages/organizer/organizer_placeholder_cover.dart';
import 'package:catch_test_support/goldens/golden_pump.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _portrait = FileImage(repoFile('test/goldens/fixtures/portrait.jpg'));
final _organizer = Organizer(
  id: 'entity-material-organizer',
  name: 'Moonmoth Social',
  description: 'Bombay moves together.',
  location: 'in-mh-mumbai',
  area: 'Bandra',
  createdAt: DateTime(2026),
);

void main() {
  testWidgets('entity materials (light + dark)', (tester) async {
    await matchCatchGolden(
      tester,
      'entity_materials',
      size: const Size(440, 1320),
      precache: <ImageProvider<Object>>[_portrait],
      builder: (context) => SingleChildScrollView(
        padding: CatchInsets.pageBody,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CatchPoster(
              media: OrganizerPlaceholderCover(organizer: _organizer),
              kicker: 'Run club · Mumbai',
              title: _organizer.name,
              tagline: _organizer.description,
              meta: 'Every Saturday · 6:30 AM',
              showArrow: false,
            ),
            gapH24,
            CatchPolaroid(
              media: CatchGradedImage(
                child: Image(image: _portrait, fit: BoxFit.cover),
              ),
              kicker: 'Was at · Sundowner 5K',
              name: 'Maya, 29',
              meta: 'Designer · Bandra',
            ),
          ],
        ),
      ),
    );
  }, tags: const ['golden']);
}
