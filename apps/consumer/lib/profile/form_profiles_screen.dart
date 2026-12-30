import 'package:catch_consumer_app/profile/form_profiles_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/domain/form_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Your forms: every form the guest sent an organiser, newest first. Each
/// row opens its review, where the guest picks the answers to keep.
class FormProfilesScreen extends ConsumerWidget {
  const FormProfilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('form-profiles-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.formProfilesTitle,
          back: CatchTopBarBack(label: l10n.youBack),
        ),
        body: FormProfilesBody(
          forms: catchAsyncStateFromAsyncValue(
            ref.watch(formProfilesControllerProvider),
          ),
          onOpen: (id) => context.pushNamed(
            Routes.formProfileReviewScreen.name,
            pathParameters: {'responseId': id},
          ),
          onLoadMore: () =>
              ref.read(formProfilesControllerProvider.notifier).loadMore(),
          onRetry: () => ref.invalidate(formProfilesControllerProvider),
        ),
      ),
    );
  }
}

/// The forms list in each state: placeholders while loading, the error with
/// a retry, an empty state, or the rows with a load-more action and the
/// note on who sees the answers.
class FormProfilesBody extends StatelessWidget {
  const FormProfilesBody({
    super.key,
    required this.forms,
    required this.onOpen,
    required this.onLoadMore,
    required this.onRetry,
  });

  final CatchAsyncState<FormProfilesState> forms;
  final ValueChanged<String> onOpen;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = forms.isSettledData ? forms.value : null;
    final error = forms.retrying ? null : forms.error;
    if (state == null && error != null) {
      return CatchLocalizedErrorState(
        error,
        title: l10n.loadFailedYourForms,
        context: AppErrorContext.profile,
        onRetry: onRetry,
      );
    }
    // A reload shows placeholders again rather than stale rows.
    if (state == null) {
      return const CatchPageBody.screen(
        lane: CatchPageBodySize.reading,
        children: [FormProfilesSkeleton()],
      );
    }
    final page = state.page;
    if (page.items.isEmpty && page.nextCursor == null) {
      return CatchPageBody.screen(
        body: CatchEmptyState.because(
          CatchEmptyReason.fillsItself(
            title: l10n.formProfilesEmptyTitle,
            message: l10n.emptyYourFormsBody,
          ),
          icon: CatchIcons.document,
        ),
        children: const [],
      );
    }
    final rows = [...page.items]
      ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    return CatchPageBody.screen(
      lane: CatchPageBodySize.reading,
      children: [
        if (CatchFilled.of(rows) case final rows?)
          CatchSection(
            children: [
              for (final row in rows)
                FormProfileRowTile(
                  row: row,
                  onTap: () => onOpen(row.responseId),
                ),
            ],
          ),
        if (state.error case final error?)
          CatchSection.failed(
            key: const ValueKey<String>('form-profiles-more-failed'),
            message: appErrorMessage(
              error,
              l10n: l10n,
              context: AppErrorContext.profile,
            ),
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onLoadMore,
          ),
        // The failed row above already asks for the next page again.
        if (page.nextCursor != null && state.error == null)
          CatchButton(
            label: l10n.formProfilesLoadMore,
            status: state.loadingMore
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: state.loadingMore ? null : onLoadMore,
            variant: CatchButtonVariant.secondary,
          ),
        CatchText(
          l10n.formProfilesPrivacyNote,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    );
  }
}

/// One form: its title, the organiser and the day it was sent, and whether
/// the guest has reviewed it yet.
class FormProfileRowTile extends StatelessWidget {
  const FormProfileRowTile({super.key, required this.row, required this.onTap});

  final FormProfileSummary row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final sent = row.submittedAt.toLocal();
    final pattern = sent.year == DateTime.now().year ? 'd MMM' : 'd MMM y';
    final reviewed = row.claimedAt != null;
    return CatchIndexRow(
      key: ValueKey<String>('form-profile-${row.responseId}'),
      title: row.formTitle,
      titleMaxLines: 2,
      // The organiser and date sit in the meta line, which wraps at large
      // text where a subtitle would cut off.
      meta: l10n.formProfilesRowSubtitle(
        organizer: row.organizerName ?? l10n.formProfilesOrganizerFallback,
        date: DateFormat(pattern, locale).format(sent),
      ),
      footer: !reviewed
          ? null
          : CatchText(
              row.cardFieldCount > 0
                  ? l10n.formProfilesSavedAnswers(count: row.cardFieldCount)
                  : l10n.formProfilesNoCardAnswers,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            ),
      badge: reviewed
          ? null
          : CatchIndexRowBadge(
              label: l10n.formProfilesToReview,
              tone: CatchBadgeTone.warning,
            ),
      onTap: onTap,
      end: const CatchRowEnd.opens(),
    );
  }
}

/// Forms still loading: the list's rows as placeholders.
class FormProfilesSkeleton extends StatelessWidget {
  const FormProfilesSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSkeleton.content(
      child: CatchSection(
        children: [
          for (var index = 0; index < 4; index++)
            CatchIndexRow(
              title: l10n.formProfilesTitle,
              subtitle: l10n.formProfilesOrganizerFallback,
              onTap: null,
              end: const CatchRowEnd.none(),
            ),
        ],
      ),
    );
  }
}
