/// Whether a field's label says that it may be left empty.
enum CatchFieldLabelTextMode {
  visible,
  optional;

  bool get isOptional => this == optional;
}
