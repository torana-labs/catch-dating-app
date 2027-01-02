import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_practice_role_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Chooses who helps guests and groups in the practice, never who runs it.
class EventRehearsalPracticeRoleSection extends ConsumerStatefulWidget {
  const EventRehearsalPracticeRoleSection({super.key, required this.scope});
  final RehearsalPracticeRoleScope scope;

  @override
  ConsumerState<EventRehearsalPracticeRoleSection> createState() =>
      _EventRehearsalPracticeRoleSectionState();
}

class _EventRehearsalPracticeRoleSectionState
    extends ConsumerState<EventRehearsalPracticeRoleSection> {
  static const _host = 'host';

  /// Why the last choice did not go through.
  Object? _refused;

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final query = eventRehearsalAssistanceProvider(scope.sessionId);
    final role = eventRehearsalPracticeRoleControllerProvider(scope);
    final selected = ref.watch(role);
    final l10n = context.l10n;
    return CatchAsyncBoundary<RehearsalAssistanceReview>(
      value: ref.watch(query),
      initialLoadTimeout: null,
      onRetry: () => ref.read(query.notifier).reload(),
      loadingBuilder: (_) => CatchSection(
        more: CatchSectionMore(
          label: l10n.hostEventsStillLoading,
          status: CatchButtonStatus.loading,
          onPressed: () {},
        ),
        children: const [],
      ),
      errorBuilder: (_, error, _, retry) =>
          CatchLocalizedErrorBanner(error, onRetry: retry),
      builder: (_, review) {
        final staff = review.snapshot.staffReview;
        if (staff == null ||
            staff.clockId != scope.clockId ||
            !staff.isManager) {
          return CatchNotice.inline(
            body: l10n.eventAssistanceVisitChanged,
            tone: CatchNoticeTone.neutral,
          );
        }
        return CatchSection(
          footer: switch (_refused) {
            null => null,
            final error => CatchLocalizedErrorBanner(error),
          },
          children: [
            CatchChoiceField<String>(
              key: const ValueKey('practice.role'),
              label: l10n.hostEventRehearsalAssistanceRole,
              help: l10n.hostEventRehearsalAssistanceRoleBody,
              value: selected ?? _host,
              options: [
                for (final id in [
                  _host,
                  ...staff.operators.keys,
                  if (selected != null &&
                      !staff.operators.containsKey(selected))
                    selected,
                ])
                  CatchSelectionMenuItem(
                    value: id,
                    label: id == _host
                        ? l10n.hostEventRehearsalHostRole
                        : staff.operators[id]?.displayName ??
                              l10n.hostEventRehearsalUnavailableRole,
                  ),
              ],
              onChanged: (id) {
                Object? refused;
                try {
                  ref
                      .read(role.notifier)
                      .select(review, id == _host ? null : id);
                } on Object catch (error) {
                  refused = error;
                }
                setState(() => _refused = refused);
              },
            ),
          ],
        );
      },
    );
  }
}
