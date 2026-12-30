import 'package:catch_host_app/organizer/page_edit_body.dart';
import 'package:catch_host_app/organizer/page_edit_state.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/widgets/organizer_detail_body.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The guest page beside the editor: the page the server would publish now,
/// with [draft]'s unsaved words on it.
///
/// It only reads. Nothing on it can be pressed, and what the host types
/// reaches guests through Save changes alone.
class OrganizerPageEditPreview extends ConsumerWidget {
  const OrganizerPageEditPreview({
    super.key,
    required this.organizer,
    required this.draft,
    required this.onFinishDetails,
  });

  final Organizer organizer;
  final PageEditDraft draft;

  /// Goes to the details beside it that the page still needs.
  final VoidCallback onFinishDetails;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final provider = organizerPagePreviewProvider(organizer.id);
    final read = catchAsyncStateFromAsyncValue(ref.watch(provider));
    final now = ref.watch(appClockProvider).now();
    final page = read.value;
    final Widget body;
    if (page != null) {
      final typed = pageEditPreview(
        page,
        organizer: organizer,
        draft: draft,
        cityLabel: cityLabel,
        typeLabel: (type) => organizerTypeLabel(l10n, type),
      );
      body = CatchRoot(
        // The page speaks in the guests' voice, as View page shows it.
        register: CatchRegister.app,
        child: ExcludeFocus(
          child: IgnorePointer(
            child: OrganizerDetailBody(
              state: OrganizerDetailBodyState.fromPage(
                page: typed,
                organizer: pageEditPreviewOrganizer(organizer, draft),
                upcomingEvents: typed.comingUpAt(now),
                isHost: true,
                isAuthenticated: true,
                appRole: AppRole.host,
                now: now,
              ),
              now: now,
              // Drawn as guests get them; IgnorePointer keeps them still.
              onReport: () {},
              onEventSelected: (_) {},
              onViewHostProfile: (_) {},
              onLinkSelected: (_) {},
              onContactSelected: (_) {},
            ),
          ),
        ),
      );
    } else if (read.hasError) {
      body = CatchLocalizedErrorState(
        read.error!,
        title: l10n.loadFailedYourPage,
        context: AppErrorContext.organizer,
        onRetry: () => ref.retryFailedReads(read.error, composition: provider),
      );
    } else if (read.isLoading) {
      body = const CatchPageBody.screen(
        child: CatchSkeleton.page(CatchSkeletonBlock.detail),
      );
    } else {
      body = CatchPageBody.screen(
        child: CatchEmptyState.because(
          CatchEmptyReason.needsFirst(
            title: l10n.pagePreviewUnavailableTitle,
            message: l10n.emptyPagePreviewBody,
            action: CatchEmptyAction(
              key: const ValueKey<String>('page-preview-finish'),
              label: l10n.emptyPagePreviewAction,
              onPressed: onFinishDetails,
            ),
          ),
          icon: CatchIcons.organizer,
        ),
      );
    }
    // How the page differs from what guests see, once there is a page.
    final note = page == null
        ? null
        : !draft.listed
        ? l10n.hostOrganizerPagePreviewPrivate
        : draft == PageEditDraft.of(organizer)
        ? null
        : l10n.hostOrganizerPagePreviewUnsaved;
    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostOrganizerPagePreviewTitle,
        ),
        body: note == null
            ? body
            : CatchStack(
                children: [
                  // Under the bar, whose own status line keeps to one line.
                  CatchPageBody.screen(
                    pt: CatchSpacing.s0,
                    pb: CatchSpacing.s0,
                    child: CatchText(
                      note,
                      variant: CatchTextVariant.bodyMeta,
                      tone: CatchTextTone.secondary,
                    ),
                  ),
                  body,
                ],
              ),
      ),
    );
  }
}
