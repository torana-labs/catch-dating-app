/// The People tab's views on the audience route, named in links as `view`.
///
/// [people], [messages] and [forms] are the three views the People screen
/// switches between; [audiences] and [requests] open People, and
/// [responses] is a form's responses on the same route.
enum HostAudienceView {
  people,
  messages,
  audiences,
  forms,
  responses,
  requests;

  /// The views the People screen's switcher shows, in order.
  static const List<HostAudienceView> switched = [people, messages, forms];

  /// The switcher's view for this link: People for every view it doesn't
  /// show.
  HostAudienceView get switchedView =>
      switched.contains(this) ? this : HostAudienceView.people;
}

HostAudienceView hostAudienceViewFromName(String? name) =>
    HostAudienceView.values.firstWhere(
      (view) => view.name == name,
      orElse: () => HostAudienceView.people,
    );
