import 'package:catch_consumer_app/catches/filters_body.dart';
import 'package:catch_consumer_app/catches/filters_controller.dart';
import 'package:catch_consumer_app/catches/filters_screen_state.dart';
import 'package:catch_consumer_app/catches/swipe_keys.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

export 'package:catch_consumer_app/catches/filters_body.dart';
export 'package:catch_consumer_app/catches/filters_screen_state.dart';

/// Who someone sees in their list after an event.
class FiltersScreen extends ConsumerStatefulWidget {
  const FiltersScreen({super.key});

  @override
  ConsumerState<FiltersScreen> createState() => _FiltersScreenState();
}

class _FiltersScreenState extends ConsumerState<FiltersScreen> {
  RangeValues? _draftAgeRange;
  Set<Gender>? _draftInterestedIn;
  bool _didResetMutation = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didResetMutation) return;
    _didResetMutation = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FiltersController.saveFiltersMutation.reset(ref);
    });
  }

  FiltersPreferencesState? _stateFor({
    required UserProfile? user,
    required bool saving,
  }) {
    if (user == null) return null;
    final state = FiltersPreferencesState.fromProfile(
      user: user,
      draftAgeRange: _draftAgeRange,
      draftInterestedIn: _draftInterestedIn,
      saving: saving,
    );
    _draftAgeRange ??= state.content.ageRange;
    _draftInterestedIn ??= state.content.interestedIn;
    return state;
  }

  Future<void> _save(FiltersPreferencesState state) async {
    final request = state.saveRequest;
    try {
      await FiltersController.saveFiltersMutation.run(ref, (tx) async {
        await tx
            .get(filtersControllerProvider.notifier)
            .saveFilters(
              uid: request.uid,
              minAgePreference: request.minAgePreference,
              maxAgePreference: request.maxAgePreference,
              interestedInGenders: request.interestedInGenderNames,
            );
      });
    } catch (_) {
      // listenToCatchMutationErrors owns user-facing error display.
    }
  }

  void _reset(FiltersPreferencesState state) {
    setState(() {
      _draftAgeRange = state.savedAgeRange;
      _draftInterestedIn = state.savedInterestedIn;
    });
  }

  void _retryProfile() => ref.invalidate(watchUserProfileProvider);

  void _leave() => context.canPop()
      ? context.pop()
      : context.goNamed(Routes.swipeHubScreen.name);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final profileAsync = ref.watch(watchUserProfileProvider);
    final profileState = catchAsyncStateFromAsyncValue(profileAsync);
    final saving = ref.watch(FiltersController.saveFiltersMutation).isPending;
    final preferences = _stateFor(user: profileState.value, saving: saving);

    ref.listen(FiltersController.saveFiltersMutation, (prev, next) {
      if (prev?.isPending == true && next.isSuccess) _leave();
    });
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [FiltersController.saveFiltersMutation],
    );

    final close = saving ? null : _leave;
    final ready = preferences;
    return PopScope(
      canPop: !saving,
      child: CatchRoot(
        child: CatchScreen(
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            status: l10n.swipesFiltersScreenKickerAfterEvent,
            title: l10n.swipesFiltersScreenTitleFilters,
            back: CatchTopBarBack(
              close: true,
              label: l10n.swipesFiltersScreenTooltipCloseFilters,
              onPressed: close,
            ),
            action: CatchTopBarAction(
              label: l10n.swipesFiltersScreenLabelReset,
              onPressed: ready != null && ready.resetEnabled
                  ? () => _reset(ready)
                  : null,
            ),
          ),
          // Without a profile there is nothing to choose, so nothing to apply.
          dock: !profileState.hasData || ready != null
              ? CatchDock(
                  secondary: CatchDockAction(
                    label: l10n.swipesFiltersScreenLabelCancel,
                    onPressed: close,
                  ),
                  primary: CatchDockAction(
                    key: SwipeKeys.applyFiltersButton,
                    label: l10n.swipesFiltersScreenLabelApplyFilters,
                    onPressed: ready != null && ready.applyEnabled
                        ? () => _save(ready)
                        : null,
                    loading: saving,
                  ),
                )
              : null,
          body: switch (profileAsync) {
            AsyncError(:final error) => CatchLocalizedErrorState(
              error,
              title: l10n.loadFailedYourProfile,
              context: AppErrorContext.profile,
              onRetry: _retryProfile,
            ),
            AsyncData(value: null) => CatchPageBody.screen(
              body: CatchEmptyState.because(
                CatchEmptyReason.needsFirst(
                  title: l10n.afterEventNeedsProfileAction,
                  message: l10n.emptyWhoYouMeetNoProfileYetBody,
                  action: CatchEmptyAction(
                    key: const ValueKey<String>('filters-set-up-profile'),
                    label: l10n.emptyEditProfileNoProfileYetAction,
                    onPressed: () => context.push(
                      profileCompletionLocation(
                        from: Routes.filtersScreen.path,
                      ),
                    ),
                  ),
                ),
                icon: CatchIcons.person,
              ),
              children: const [],
            ),
            _ when ready != null => FiltersBody(
              state: ready.content,
              onAgeRangeChanged: (values) =>
                  setState(() => _draftAgeRange = values),
              onGenderToggled: (gender) => setState(() {
                final next = {...ready.content.interestedIn};
                if (!next.add(gender)) next.remove(gender);
                _draftInterestedIn = next;
              }),
            ),
            _ => const FiltersBody.loading(),
          },
        ),
      ),
    );
  }
}
