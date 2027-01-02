/// How the digits after a dialling code are grouped when a number is read.
const _groups = {
  '91': [5, 5],
  '977': [3, 3, 4],
  '971': [2, 3, 4],
  '65': [4, 4],
  '44': [4, 6],
  '61': [3, 3, 3],
  '1': [3, 3, 4],
};

/// A stored number written for reading, such as `+91 98200 00010`. Anything
/// else, and a number from a country not listed here, comes back as it is.
String phoneForReading(String value) {
  if (!RegExp(r'^\+\d+$').hasMatch(value)) return value;
  for (final MapEntry(key: code, value: groups) in _groups.entries) {
    final length = groups.reduce((sum, group) => sum + group);
    if (!value.startsWith('+$code') ||
        value.length != 1 + code.length + length) {
      continue;
    }
    final parts = ['+$code'];
    var start = 1 + code.length;
    for (final group in groups) {
      parts.add(value.substring(start, start += group));
    }
    return parts.join(' ');
  }
  return value;
}
