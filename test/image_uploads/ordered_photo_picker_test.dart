import 'dart:convert';
import 'dart:typed_data';

import 'package:catch_platform/media/ordered_photo_picker.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('a tile names one tappable action, and its press layer adds none', () {
    Widget host(Widget tile) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 160, height: 200, child: tile),
        ),
      ),
    );

    testWidgets("a failed photo's banner is one tappable retry", (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          OrderedPhotoTile(
            photo: OrderedPhotoPreview(
              id: 'failed',
              bytes: _pngBytes(),
              status: OrderedPhotoStatus.failed,
            ),
            index: 0,
            showCoverBadge: false,
            onRetry: () {},
          ),
        ),
      );
      await tester.pump();

      final tappable = _tappableNodes(tester);
      expect(tappable, hasLength(1));
      expect(
        tappable.single,
        isSemantics(
          label: 'Upload failed. Retry',
          isButton: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('an uploading banner has no tap action', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          OrderedPhotoTile(
            photo: OrderedPhotoPreview(
              id: 'uploading',
              bytes: _pngBytes(),
              status: OrderedPhotoStatus.uploading,
              progress: 0.4,
            ),
            index: 0,
            showCoverBadge: false,
            onRetry: () {},
          ),
        ),
      );
      await tester.pump();

      expect(find.bySemanticsLabel('Uploading… 40%'), findsOneWidget);
      expect(_tappableNodes(tester), isEmpty);
      semantics.dispose();
    });
  });
}

/// Every semantics node on screen that takes a tap.
List<SemanticsNode> _tappableNodes(WidgetTester tester) {
  final nodes = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    if (node.getSemanticsData().hasAction(SemanticsAction.tap)) {
      nodes.add(node);
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(tester.getSemantics(find.byType(Scaffold)));
  return nodes;
}

Uint8List _pngBytes() {
  return base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUl'
    'EQVQIHWP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
  );
}
