import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The title over a gallery page. The gallery's own, so no product text style
/// stays alive only because pages are named with it.
TextStyle galleryTitleStyle(BuildContext context) => CatchTextStyles.cardTitle(
  context,
).merge(CatchPlatformTokens.typography.headline);
