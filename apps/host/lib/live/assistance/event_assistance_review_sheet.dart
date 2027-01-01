import 'dart:async';

import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Starts a save. What goes wrong is said in the sheet and stays there.
typedef EventAssistanceRun = void Function(Future<Object?> Function() action);

/// Reads what one decision is about, then hands it to [builder], which draws
/// the sheet. Live and practice sheets differ only in what they read and save.
class EventAssistanceReviewSheet<T> extends StatefulWidget {
  const EventAssistanceReviewSheet({
    super.key,
    required this.title,
    required this.value,
    required this.canDismiss,
    required this.onReload,
    required this.builder,
    this.unavailable,
    this.unavailableTitle,
  });

  /// The title while there is nothing to decide on yet.
  final String title;

  /// The title when nobody may look here any more, if [title] says too much,
  /// such as a guest's name.
  final String? unavailableTitle;
  final AsyncValue<T> value;

  /// False while a choice is on its way.
  final bool canDismiss;

  /// Why nobody can decide anything here, such as after signing out.
  final Object? unavailable;
  final VoidCallback onReload;

  /// `failure` is why the last save did not start; the editor itself knows why
  /// one that started failed.
  final Widget Function(
    BuildContext context,
    T review,
    EventAssistanceRun run,
    Object? failure,
  )
  builder;

  @override
  State<EventAssistanceReviewSheet<T>> createState() =>
      _EventAssistanceReviewSheetState<T>();
}

class _EventAssistanceReviewSheetState<T>
    extends State<EventAssistanceReviewSheet<T>> {
  Object? _failure;

  T? _reviewOf(EventAssistanceReviewSheet<T> sheet) =>
      catchAsyncStateFromAsyncValue(sheet.value).value;

  @override
  void didUpdateWidget(EventAssistanceReviewSheet<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(_reviewOf(oldWidget), _reviewOf(widget))) _failure = null;
  }

  void _run(Future<Object?> Function() action) {
    if (_failure != null) setState(() => _failure = null);
    unawaited(() async {
      try {
        await action();
      } on Object catch (error) {
        if (mounted) setState(() => _failure = error);
      }
    }());
  }

  @override
  Widget build(BuildContext context) {
    final unavailable = widget.unavailable;
    return PopScope(
      canPop: widget.canDismiss,
      child: unavailable != null
          ? CatchSheet.sections([
              CatchLocalizedErrorBanner(unavailable),
            ], title: widget.unavailableTitle ?? widget.title)
          : CatchAsyncBoundary<T>(
              value: widget.value,
              initialLoadTimeout: null,
              onRetry: widget.onReload,
              loadingBuilder: (_) => CatchSheet.sections(const [
                EventAssistanceLoadingSection(),
              ], title: widget.title),
              errorBuilder: (_, error, _, retry) => CatchSheet.sections([
                CatchLocalizedErrorBanner(error, onRetry: retry),
              ], title: widget.title),
              builder: (context, review) =>
                  widget.builder(context, review, _run, _failure),
            ),
    );
  }
}

/// The shape of a few rows while they are being read.
class EventAssistanceLoadingSection extends StatelessWidget {
  const EventAssistanceLoadingSection({super.key, this.rows = 2});

  final int rows;

  @override
  Widget build(BuildContext context) => CatchSkeleton.content(
    child: CatchSection(
      children: [
        for (var row = 0; row < rows; row += 1)
          CatchLinkRow(
            title: CatchSkeleton.sampleRecordTitle,
            support: CatchSkeleton.sampleDescriptionText,
            onTap: () {},
          ),
      ],
    ),
  );
}

/// What the sheet was opened for is not there: one sentence, and a way to
/// read it again.
class EventAssistanceMissingSheet extends StatelessWidget {
  const EventAssistanceMissingSheet({
    super.key,
    required this.title,
    required this.message,
    required this.onReload,
  });

  final String title;
  final String message;
  final VoidCallback? onReload;

  @override
  Widget build(BuildContext context) => CatchSheet.sections(
    [CatchNotice.inline(body: message, tone: CatchNoticeTone.neutral)],
    title: title,
    primary: onReload == null
        ? null
        : CatchDockAction(
            label: context.l10n.eventAssistanceVisitReload,
            onPressed: onReload,
          ),
    secondary: CatchDockAction(
      label: context.l10n.eventAssistanceVisitDone,
      onPressed: () => Navigator.of(context).pop(),
    ),
  );
}
