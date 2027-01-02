import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the screen frame publishes and clears floating shell geometry '
      'for a page of sections', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 640)),
          child: CatchTabViewportScope(
            index: 0,
            bottomOverlayInset: 88,
            bottomBarPlacement: CatchTabViewportScopePlacement.floating,
            child: Scaffold(
              body: SizedBox(
                width: 390,
                height: 640,
                child: CatchScreen(
                  body: CatchPageBody.sections([
                    Builder(
                      builder: (context) {
                        final obstruction =
                            CatchFieldVisibilityScope.bottomObstructionOf(
                              context,
                            );
                        return Text('obstruction:$obstruction');
                      },
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('obstruction:88.0'), findsOneWidget);
    // The frame's page scroll ends clear of the floating bar (88) after the
    // body's own terminal breathing room (screenPb); the body adds no
    // scroll of its own, so the frame's is the only one.
    expect(
      tester
          .widget<SliverPadding>(
            find.byKey(const ValueKey<String>('catch_screen.body')),
          )
          .padding,
      const EdgeInsets.only(bottom: 88),
    );

    final bodyPadding = tester.widget<Padding>(
      find
          .descendant(
            of: find.byType(CatchPageBody),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Padding &&
                  widget.child is CatchFieldInteractionPlaneScope,
            ),
          )
          .first,
    );
    expect(
      bodyPadding.padding,
      const EdgeInsets.fromLTRB(
        CatchSpacing.screenPx,
        CatchSpacing.screenPt,
        CatchSpacing.screenPx,
        CatchSpacing.screenPb,
      ),
    );
  });
}
