import 'package:flutter/widgets.dart';

/// DRAFT ONLY. Facts the page record already holds and the app's model does
/// not read yet. At build time these come from [OrganizerPage].
class OrganizerPageDraft extends InheritedWidget {
  const OrganizerPageDraft({
    super.key,
    required super.child,
    this.category,
    this.headline,
    this.nightsHosted = 0,
    this.links = const [],
    this.facts = const [],
  });

  final String? category;
  final String? headline;
  final int nightsHosted;
  final List<({IconData icon, String title, String? subtitle})> links;
  final List<({String label, String value})> facts;

  static OrganizerPageDraft? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OrganizerPageDraft>();

  @override
  bool updateShouldNotify(OrganizerPageDraft oldWidget) => false;
}
