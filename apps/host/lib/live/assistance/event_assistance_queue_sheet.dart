import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A list to work through: what still waits for an answer first, then one page
/// of the rest. The live and the practice sheets share it.
class EventAssistanceQueueSheet<T> extends StatelessWidget {
  const EventAssistanceQueueSheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onReload,
    required this.builder,
    this.pending = const [],
    this.filter,
  });

  final String title;
  final String subtitle;

  /// Changes nobody knows the outcome of.
  final List<Widget> pending;

  /// Which part of the list shows; it stays while that part loads.
  final Widget? filter;
  final AsyncValue<T> value;
  final VoidCallback onReload;
  final CatchAsyncBoundaryDataBuilder<T> builder;

  @override
  Widget build(BuildContext context) => CatchSheet.sections(
    [
      if (pending.isNotEmpty) CatchSection(children: pending),
      ?filter,
      CatchAsyncBoundary<T>(
        value: value,
        initialLoadTimeout: null,
        onRetry: onReload,
        loadingBuilder: (_) => CatchSection(
          more: CatchSectionMore(
            label: context.l10n.hostEventsStillLoading,
            status: CatchButtonStatus.loading,
            onPressed: () {},
          ),
          children: const [],
        ),
        errorBuilder: (_, error, _, retry) =>
            CatchLocalizedErrorBanner(error, onRetry: retry),
        builder: builder,
      ),
    ],
    title: title,
    subtitle: subtitle,
    action: CatchSectionAction(
      label: context.l10n.eventAssistanceVisitReload,
      onPressed: onReload,
    ),
  );
}

/// The pages before and after the one that shows, when there are any.
class EventAssistancePagerSection extends StatelessWidget {
  const EventAssistancePagerSection({
    super.key,
    required this.previousLabel,
    required this.nextLabel,
    required this.onPrevious,
    required this.onNext,
  });

  final String previousLabel, nextLabel;
  final VoidCallback? onPrevious, onNext;

  @override
  Widget build(BuildContext context) => CatchStack(
    direction: CatchStackDirection.row,
    wrap: true,
    children: [
      if (onPrevious != null)
        CatchButton(
          label: previousLabel,
          variant: CatchButtonVariant.secondary,
          onPressed: onPrevious,
        ),
      if (onNext != null)
        CatchButton(
          label: nextLabel,
          variant: CatchButtonVariant.secondary,
          onPressed: onNext,
        ),
    ],
  );
}
