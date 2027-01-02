import 'package:catch_consumer_app/catches/filters_body.dart';
import 'package:catch_consumer_app/catches/filters_controller.dart';
import 'package:catch_consumer_app/catches/filters_screen_state.dart';
import 'package:catch_consumer_app/catches/swipe_keys.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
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

  void _save(FiltersPreferencesState state) {
    final request = state.saveRequest;
    FiltersController.saveFiltersMutation.run(ref, (tx) async {
      await tx
          .get(filtersControllerProvider.notifier)
          .saveFilters(
            uid: request.uid,
            minAgePreference: request.minAgePreference,
            maxAgePreference: request.maxAgePreference,
            interestedInGenders: request.interestedInGenderNames,
          );
    }).ignore();
  }

  /// A change to what will be saved takes away why the last save failed.
  void _edit(VoidCallback change) {
    // The page closes once the save is through, so a change now would be lost.
    if (ref.read(FiltersController.saveFiltersMutation).isPending) return;
    setState(change);
    if (ref.read(FiltersController.saveFiltersMutation).hasError) {
      FiltersController.saveFiltersMutation.reset(ref);
    }
  }

  void _reset(FiltersPreferencesState state) {
    _edit(() {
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
    final save = ref.watch(FiltersController.saveFiltersMutation);
    final saving = save.isPending;
    final preferences = _stateFor(user: profileState.value, saving: saving);

    ref.listen(FiltersController.saveFiltersMutation, (prev, next) {
      if (prev?.isPending == true && next.isSuccess) _leave();
    });

    final ready = preferences;
    final data = switch (profileAsync) {
      AsyncError(:final error) => catchDataFailed<FiltersBodyState>(
        context,
        error,
        failed: l10n.swipesFiltersScreenFailed,
        errorContext: AppErrorContext.profile,
        onRetry: _retryProfile,
      ),
      AsyncData(value: null) => CatchData<FiltersBodyState>.empty(
        CatchEmptyState(
          icon: CatchIcons.person,
          title: l10n.userProfileProfileScreenTitleProfileNotAvailable,
          message: l10n.userProfileProfileScreenMessageFinishOnboardingOrSign,
          actions: [
            CatchButton(
              label: l10n.youFinishProfile,
              onPressed: () => context.push(
                profileCompletionLocation(from: Routes.filtersScreen.path),
              ),
            ),
          ],
        ),
      ),
      _ when ready != null => CatchData.ready(ready.content),
      _ => const CatchData<FiltersBodyState>.loading(),
    };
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
              onPressed: () {
                if (!saving) _leave();
              },
            ),
            action: CatchTopBarAction(
              label: l10n.swipesFiltersScreenLabelReset,
              onPressed: ready == null ? null : () => _reset(ready),
            ),
          ),
          dock: profileState.isLoading || ready != null
              ? CatchDock(
                  header: save.hasError
                      ? CatchLocalizedErrorBanner.mutation(
                          mutation: save,
                          context: AppErrorContext.profile,
                        )
                      : null,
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
          body: FiltersBody(
            data: data,
            onAgeRangeChanged: (values) => _edit(() => _draftAgeRange = values),
            onGenderToggled: (gender) => _edit(() {
              final next = {...?_draftInterestedIn};
              if (!next.add(gender)) next.remove(gender);
              _draftInterestedIn = next;
            }),
          ),
        ),
      ),
    );
  }
}
