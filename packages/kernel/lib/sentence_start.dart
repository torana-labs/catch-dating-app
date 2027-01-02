/// Words somebody else wrote, at the start of a line of ours.
extension SentenceStart on String {
  /// The same words with the first letter as a capital.
  String get sentenceStart =>
      isEmpty ? this : replaceRange(0, 1, this[0].toUpperCase());
}
