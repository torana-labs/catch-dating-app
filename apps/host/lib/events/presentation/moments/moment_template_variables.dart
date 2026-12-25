/// A template's variables as the message editor shows them: one `name = value`
/// a line.
String momentVariablesText(Map<String, String> variables) =>
    variables.entries.map((entry) => '${entry.key}=${entry.value}').join('\n');

/// The variables in [text]; a line without a name is left out.
Map<String, String> momentVariablesFromText(String text) {
  final variables = <String, String>{};
  for (final line in text.split('\n')) {
    final trimmed = line.trim();
    final split = trimmed.indexOf('=');
    if (split <= 0) continue;
    variables[trimmed.substring(0, split).trim()] = trimmed
        .substring(split + 1)
        .trim();
  }
  return variables;
}
