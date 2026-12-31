import 'package:material_ui/material_ui.dart';

/// Lets packages that still build Flutter's deprecated SDK Material widgets
/// draw inside the app: country_code_picker, skeletonizer, mobile_scanner,
/// flutter_reorderable_grid_view, google_maps_flutter and qr_flutter.
///
/// It gives them an SDK theme mapped from the app's theme and the SDK's
/// Material localizations. The app root mounts it once, above every route.
/// Every other app root, such as a capture, golden or feature-test harness,
/// mounts it through [MaterialSdkBridge.builder], so a dialog one of those
/// packages opens finds the same theme and localizations as in the app.
/// Remove it once those packages move to material_ui.
class MaterialSdkBridge extends StatelessWidget {
  const MaterialSdkBridge({super.key, required this.child});

  final Widget child;

  /// A `MaterialApp.builder` that mounts the bridge above the navigator, so
  /// every route and dialog sits under it, around what [inner] builds.
  ///
  /// @internal Every test, picture and gallery root mounts the bridge this way.
  static TransitionBuilder builder([TransitionBuilder? inner]) =>
      (context, child) => MaterialSdkBridge(
        child: inner == null
            ? child ?? const SizedBox.shrink()
            : inner(context, child),
      );

  @override
  Widget build(BuildContext context) =>
      // ignore: deprecated_member_use
      MaterialUiCompatibilityBridge(child: child);
}
