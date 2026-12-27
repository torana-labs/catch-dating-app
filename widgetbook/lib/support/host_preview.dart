import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// [child] as the Host app draws it. Host sets its register once at its own
/// root (`HostPlatformApp`), which Widgetbook does not run, so a Host preview
/// without this shows section titles in the guest app's brand font.
Widget hostPreview(Widget child) =>
    CatchRoot(register: CatchRegister.quiet, child: child);
