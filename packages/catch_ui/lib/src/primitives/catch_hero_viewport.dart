import 'package:material_ui/material_ui.dart';

/// Shared Hero viewport for card flights with transparent Material chrome.
class CatchHeroViewport extends StatelessWidget {
  const CatchHeroViewport({super.key, required this.tag, required this.child});

  final Object tag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: tag,
      transitionOnUserGestures: true,
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}
