#!/usr/bin/env python3
"""One word per idea in the kit. Run once at the repository's root, then
`dart format` the files it lists. Running it again changes nothing.

  semanticsLabel  -> semanticLabel    everywhere but on Flutter's own pieces
  onPress         -> onTap            tiles, surfaces and rows; buttons say onPressed
  CatchNotice(    -> CatchNotice.floating(
  CatchNotice.inline( -> CatchNotice( the message in the page has the short name
"""
import re
import subprocess

# Flutter's and a package's own pieces that say semanticsLabel.
FOREIGN = ("Text", "Text.rich", "TextSpan", "SelectableText", "QrImageView",
           "CircularProgressIndicator", "LinearProgressIndicator", "RefreshIndicator")


def files(*globs):
    out = subprocess.run(["git", "ls-files", "--", *globs], capture_output=True, text=True, check=True)
    return [f for f in out.stdout.split("\n") if f and "/generated/" not in f]


def enclosing_call(text, at):
    """The name of the call whose arguments hold the offset `at`."""
    depth = 0
    for i in range(at - 1, -1, -1):
        c = text[i]
        if c in ")]}":
            depth += 1
        elif c in "([{":
            if depth == 0:
                if c != "(":
                    return ""
                m = re.search(r"([\w.]+)(?:<[^<>()]*>)?$", text[:i])
                return m.group(1) if m else ""
            depth -= 1
    return ""


def semantic(text):
    def swap(m):
        if re.match(r"\s*:", text[m.end():]) and enclosing_call(text, m.start()) in FOREIGN:
            return m.group(0)
        if text[:m.start()].endswith("qr."):
            return m.group(0)
        return "semanticLabel"
    # A private field is named by its constructor argument without the underscore.
    text = re.sub(r"\b_semanticsLabel\b", "_semanticLabel", text)
    return re.sub(r"\bsemanticsLabel\b", swap, text)


KIT_NOTICE = "packages/catch_ui/lib/src/components/catch_notice.dart"
RENAMED = "CatchNotice.floating" in open(KIT_NOTICE, encoding="utf-8").read()


def notice(text):
    if not RENAMED:
        text = re.sub(r"\bCatchNotice\(", "CatchNotice.floating(", text)
    return re.sub(r"\bCatchNotice\.inline\b", "CatchNotice", text)


changed = []


def write(path, old, new):
    if old != new:
        with open(path, "w", encoding="utf-8") as f:
            f.write(new)
        changed.append(path)


for path in files("*.dart"):
    old = open(path, encoding="utf-8").read()
    new = semantic(old)
    new = re.sub(r"\bonPress\b", "onTap", new)
    if "CatchNotice" in new:
        new = notice(new)
    write(path, old, new)

for path in files("packages/web-ui/*.ts", "packages/web-ui/*.tsx", "admin/src/*.ts", "admin/src/*.tsx", "website/src/*.ts", "website/src/*.tsx"):
    old = open(path, encoding="utf-8").read()
    write(path, old, re.sub(r"\bsemanticsLabel\b", "semanticLabel", old))

for path in files("design/components/catch/*.json", "design/components/members/*.json", "design/components/guidelines/*.md", "docs/ui_rules.md", "docs/app_architecture.md",
                  "docs/design_language.md", "packages/web-ui/src/*Notice*", "packages/web-ui/src/*noticeParity*",
                  "tool/check_catch_ui_lints.sh", "tool/ui_capture/audit/old_ways.json"):
    old = open(path, encoding="utf-8").read()
    new = re.sub(r"\bsemanticsLabel\b", "semanticLabel", old).replace("CatchNotice.inline", "CatchNotice")
    if path.endswith(("catch.surface.json", "catch.photo_grid_tile.json")):
        new = re.sub(r"\bonPress\b", "onTap", new)
    if path.endswith("catch.notice.json") and not RENAMED:
        new = (re.sub(r'("constructors": \[\s*)"CatchNotice"', r'\1"CatchNotice.floating"', new)
               .replace('"CatchNotice only', '"Not on CatchNotice.floating')
               .replace("The unnamed constructor stays the floating, dismissible notice",
                        "CatchNotice.floating is the dismissible notice"))
    write(path, old, new)

TEST = "packages/catch_ui/test/foundations/one_word_test.dart"
if not __import__("os").path.exists(TEST):
    with open(TEST, "w", encoding="utf-8") as f:
        f.write(r"""import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Buttons say `onPressed`, rows and tiles `onTap`, and what a screen reader
/// hears is `semanticLabel`. Flutter's own pieces may say it another way.
void main() {
  test('the kit has one word per idea', () {
    final other = RegExp(r'\bonPress\b|(this\.|String\?? )semanticsLabel\b');
    expect([
      for (final file in Directory('lib/src').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final (index, line) in file.readAsLinesSync().indexed)
            if (other.hasMatch(line)) '${file.path}:${index + 1}',
    ], isEmpty);
  });
}
""")
    changed.append(TEST)

print("\n".join(changed))
