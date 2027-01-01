import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('terminal gap preserves obstruction policy', (tester) async {
    const gapKey = ValueKey('terminal-gap');
    const end = CatchSpacing.screenPb;
    Future<void> pump(
      CatchTabViewportScopePlacement placement, {
      bool includeSafeArea = true,
    }) => tester.pumpWidget(
      _viewport(
        placement: placement,
        child: Column(
          children: [
            CatchScrollTerminalGap(
              key: gapKey,
              includeSafeArea: includeSafeArea,
            ),
          ],
        ),
      ),
    );
    double extent() => tester.getSize(find.byKey(gapKey)).height;

    await pump(CatchTabViewportScopePlacement.none);
    // The safe area is the padding, which the keyboard clears; the view
    // padding would leave a gap above the keyboard.
    expect(extent(), 24 + end);
    await pump(CatchTabViewportScopePlacement.floating);
    expect(
      extent(),
      88 + end,
    ); // Floating chrome includes the device safe area.
    await pump(CatchTabViewportScopePlacement.anchored);
    expect(extent(), end); // Anchored chrome already reduces the viewport.
    await pump(CatchTabViewportScopePlacement.floating, includeSafeArea: false);
    expect(extent(), end);
    expect(tester.takeException(), isNull);
  });

  testWidgets('state viewport updates visible center', (tester) async {
    const markerKey = ValueKey('state-content');
    Future<void> pump(double overlay, {bool account = true}) =>
        tester.pumpWidget(
          _viewport(
            placement: CatchTabViewportScopePlacement.floating,
            overlay: overlay,
            child: CatchStateViewport(
              accountForBottomOverlay: account,
              child: const Center(
                child: SizedBox(key: markerKey, width: 20, height: 20),
              ),
            ),
          ),
        );

    await pump(88);
    expect(tester.getCenter(find.byKey(markerKey)).dy, 156);
    await pump(40);
    expect(tester.getCenter(find.byKey(markerKey)).dy, 180);
    await pump(88, account: false);
    expect(tester.getCenter(find.byKey(markerKey)).dy, 200);
    expect(tester.takeException(), isNull);
  });
}

Widget _viewport({
  required Widget child,
  required CatchTabViewportScopePlacement placement,
  double overlay = 88,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(
      padding: EdgeInsets.only(bottom: 24),
      viewPadding: EdgeInsets.only(bottom: 34),
    ),
    child: CatchTabViewportScope(
      index: 0,
      bottomOverlayInset: overlay,
      bottomBarPlacement: placement,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 300, height: 400, child: child),
      ),
    ),
  ),
);
