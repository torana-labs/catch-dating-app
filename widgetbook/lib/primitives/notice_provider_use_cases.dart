import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/preview_layout_contracts.dart';
import 'package:widgetbook_workspace/support/widgetbook_harness.dart';

@widgetbook.UseCase(
  name: 'Empty and published notice queue',
  type: CatchNoticeControllerProvider,
  path: '[Core patterns]/Notice provider',
)
Widget noticeProviderStates(BuildContext context) => WidgetbookCatalogFrame(
  title: 'Notice provider states',
  catalogId: 'catch.notice',
  children: [
    for (final published in [false, true]) ...[
      CatchText(
        published ? 'Published notice' : 'Empty queue',
        variant: CatchTextVariant.bodySmall,
        tone: CatchTextTone.primary,
      ),
      WidgetbookViewportFrame.device(
        size: const Size(
          WidgetbookPreviewLayout.standardContractWidth,
          WidgetbookPreviewLayout.noticeStageHeight,
        ),
        child: _NoticeProviderMount(published: published),
      ),
    ],
  ],
);

class _NoticeProviderMount extends StatefulWidget {
  const _NoticeProviderMount({required this.published});

  final bool published;

  @override
  State<_NoticeProviderMount> createState() => _NoticeProviderMountState();
}

class _NoticeProviderMountState extends State<_NoticeProviderMount> {
  final _container = ProviderContainer(
    overrides: [
      catchNoticeControllerProvider.overrideWith(_StayingNoticeController.new),
    ],
  );
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    if (!widget.published) {
      _ready = true;
      return;
    }
    // Publish outside build, then mount the production consumer. Golden
    // TickerMode pauses existing Riverpod subscriptions, so the host must
    // receive the prepared state on its first read.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _container
          .read(catchNoticeControllerProvider.notifier)
          .show(
            const CatchNoticeData(
              id: 'provider-preview',
              title: 'Preferences saved',
              message: 'Your changes are ready.',
              tone: CatchNoticeTone.success,
            ),
          );
      setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    _container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => UncontrolledProviderScope(
    container: _container,
    child: !_ready
        ? const SizedBox.expand()
        : CatchNoticeOverlay(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(CatchSpacing.s4),
                child: CatchText(
                  'Page content',
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.primary,
                ),
              ),
            ),
          ),
  );
}

/// The preview's notice stays: nothing sends it away.
class _StayingNoticeController extends CatchNoticeController {
  @override
  void dismiss(String id) {}
}
