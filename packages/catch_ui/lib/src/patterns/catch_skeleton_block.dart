/// The usual shapes of a page, for its outline while it loads. Pick the one
/// the loaded page has.
enum CatchSkeletonBlock {
  /// A list of people, messages, forms or settings.
  rows,

  /// Event cards with a picture.
  cards,

  /// A conversation.
  chat,

  /// A record: a heading, then sections of rows.
  detail,

  /// Fields to fill in.
  form,

  /// Number tiles over a list.
  numbers,

  /// A grid of photos.
  photos,

  /// A wide list, such as a guest list on a desktop.
  table,

  /// A map or another full-height picture.
  map,
}
