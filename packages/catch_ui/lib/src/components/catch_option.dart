class CatchOption<T> {
  const CatchOption({
    required this.value,
    required this.label,
    this.semanticLabel,
    this.count,
  });

  final T value;
  final String label;
  final String? semanticLabel;

  /// A count after the label, in segmented controls: "Arriving 4".
  final int? count;
}
