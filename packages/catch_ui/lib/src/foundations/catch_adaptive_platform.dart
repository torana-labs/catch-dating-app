import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/foundations/catch_root.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

bool prefersCupertinoControls({TargetPlatform? platform}) {
  final effectivePlatform = platform ?? defaultTargetPlatform;
  return effectivePlatform == TargetPlatform.iOS;
}

/// Whether lists take Android's own look: each row its own piece, a lighter
/// title, the value centered at the end and no chevrons. Host does on Android;
/// the guest app and every Apple platform do not.
bool usesAndroidLists(BuildContext context) =>
    !CatchPlatformTokens.usesAppleMetrics &&
    CatchRootScope.registerOf(context) == CatchRegister.quiet;
