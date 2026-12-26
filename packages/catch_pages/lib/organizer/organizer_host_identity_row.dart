import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class OrganizerTagList extends StatelessWidget {
  const OrganizerTagList({
    super.key,
    required this.tags,
    this.tone = CatchBadgeTone.brand,
  });

  final List<String> tags;
  final CatchBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: CatchSpacing.micro6,
      runSpacing: CatchSpacing.micro6,
      children: [for (final tag in tags) CatchBadge(label: tag, tone: tone)],
    );
  }
}
