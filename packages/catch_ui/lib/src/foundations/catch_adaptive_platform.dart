import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

bool prefersCupertinoControls({TargetPlatform? platform}) {
  final effectivePlatform = platform ?? defaultTargetPlatform;
  return effectivePlatform == TargetPlatform.iOS;
}

/// Whether lists take Android's own look: each row its own piece, a lighter
/// title, the value centered at the end and no chevrons. Both apps do on
/// Android, and no Apple platform does.
bool usesAndroidLists(BuildContext context) =>
    !CatchPlatformTokens.usesAppleMetrics;
