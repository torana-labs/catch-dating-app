/// A list that is known to hold something.
///
/// A plain list can be empty, and nothing makes a screen say so. This type can
/// only be made by [CatchFilled.of], which answers null for an empty list, so
/// whoever draws the rows has already said what happens without them:
///
/// ```dart
/// if (CatchFilled.of(state.refunds) case final refunds?)
///   CatchSection(children: [for (final refund in refunds) RefundRow(refund)]),
/// ```
///
/// It is the list itself at run time, so it costs nothing.
extension type const CatchFilled<T>._(List<T> _items) implements Iterable<T> {
  /// [items], or null when there are none.
  static CatchFilled<T>? of<T>(List<T> items) =>
      items.isEmpty ? null : CatchFilled<T>._(items);

  T operator [](int index) => _items[index];
}
