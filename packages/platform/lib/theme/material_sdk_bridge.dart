import 'package:material_ui/material_ui.dart';

/// Lets packages that still build Flutter's deprecated SDK Material widgets
/// draw inside the app: country_code_picker, skeletonizer, mobile_scanner,
/// flutter_reorderable_grid_view, google_maps_flutter and qr_flutter.
///
/// It gives them an SDK theme mapped from the app's theme and the SDK's
/// Material localizations. The app root mounts it once, above every route.
/// Remove it once those packages move to material_ui.
class MaterialSdkBridge extends StatelessWidget {
  const MaterialSdkBridge({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      // ignore: deprecated_member_use
      MaterialUiCompatibilityBridge(child: child);
}
