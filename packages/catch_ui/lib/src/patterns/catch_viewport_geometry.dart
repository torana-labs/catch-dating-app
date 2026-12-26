import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/widgets.dart';

/// The measured width and size class of a [CatchViewport.box].
class CatchViewportGeometry {
  const CatchViewportGeometry({required this.width, required this.sizeClass});

  final double width;
  final CatchWindowSize sizeClass;
}

typedef CatchViewportBoxBuilder =
    Widget Function(BuildContext context, CatchViewportGeometry viewport);
