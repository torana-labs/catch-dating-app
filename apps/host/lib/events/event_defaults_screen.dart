import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_journal.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/data/organizer_event_venue_repository.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_host_app/events/event_defaults_body.dart';
import 'package:catch_host_app/events/event_defaults_changes.dart';
import 'package:catch_host_app/events/event_defaults_controller.dart';
import 'package:catch_host_app/events/event_defaults_saving.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/forms/offer_settings_state.dart';
import 'package:catch_host_app/organizer/event_policy_section.dart';
import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The organizer's event defaults: what every new event starts with, for
/// whoever may change events. It watches [hostEventDefaultsControllerProvider]
/// and saves on change through [HostEventDefaultsSaving]; who can come saves
/// with the organizer through [OrganizerEventPolicyEditor].
class HostEventDefaultsScreen extends ConsumerStatefulWidget {
  const HostEventDefaultsScreen({
    super.key,
    required this.organizerId,
    this.journal = const ManagerEventSetupDefaultsJournal(),
  });

  final String organizerId;

  /// Where an unconfirmed save waits; replaced in tests.
  final ManagerEventSetupDefaultsJournal journal;

  @override
  ConsumerState<HostEventDefaultsScreen> createState() =>
      _HostEventDefaultsScreenState();
}

class _HostEventDefaultsScreenState
    extends ConsumerState<HostEventDefaultsScreen>
    with HostEventDefaultsSaving {
  @override
  String get defaultsOrganizerId => widget.organizerId;

  @override
  ManagerEventSetupDefaultsJournal get defaultsJournal => widget.journal;

  /// The last change made here; Undo offers itself once the page shows it.
  HostEventDefaultChange? _change;
  bool _offerUndo = false;

  /// What was chosen here and is not saved yet: on its way, and waiting for
  /// that save to end. The page shows both at once.
  Map<HostEventDefault, Object?> _onItsWay = const {};
  final _waiting = <HostEventDefault, Object?>{};

  /// The host went back while something waited; the page closes after it.
  bool _leaving = false;

  static ManagerEventSetupPreferences _with(
    ManagerEventSetupPreferences defaults,
    Map<HostEventDefault, Object?> choices,
  ) => choices.entries.fold(
    defaults,
    (shown, choice) => choice.key.restore(shown, choice.value),
  );

  /// What the page shows: the newest defaults with every choice made here.
  ManagerEventSetupPreferences? get _shown => switch (newestDefaults) {
    null => null,
    final newest => _with(_with(newest.preferences, _onItsWay), _waiting),
  };

  void _changeDefaults(ManagerEventSetupPreferences next) {
    final shown = _shown;
    if (shown == null) return;
    final change = HostEventDefaultChange.between(shown, next, last: _change);
    if (change == null) return;
    _change = change;
    _offerUndo = true;
    _choose(change.setting, change.after);
  }

  static const _undoNotice = 'event-defaults-changed';

  void _undo(HostEventDefaultChange change) {
    final shown = mounted ? _shown : null;
    if (shown == null || change.undo(shown) == null) return;
    _change = null;
    _offerUndo = false;
    _choose(change.setting, change.before);
  }

  void _choose(HostEventDefault setting, Object? value) {
    setState(() => _waiting[setting] = value);
    _sendWaiting();
  }

  void _sendWaiting() {
    final newest = newestDefaults;
    if (newest == null || savingDefaults || retryDefaultsSave != null) return;
    final choices = {..._waiting};
    _waiting.clear();
    if (saveNewestDefaults(_with(newest.preferences, choices))) {
      _onItsWay = choices;
    }
  }

  @override
  void defaultsSaveEnded({required bool saved}) {
    setState(() {
      // A save that may have arrived keeps what it holds on the page, and what
      // waits behind it. One that did not leaves the page as the server has
      // it, and the page says why.
      if (retryDefaultsSave == null) _onItsWay = const {};
      if (!saved && retryDefaultsSave == null) {
        _waiting.clear();
        // A co-host's own choice of the same is not this host's to undo.
        _change = null;
        _offerUndo = false;
      }
    });
    if (saved) _sendWaiting();
    final leaves = _leaving && saved && _mayLeave;
    if (!saved || leaves) _leaving = false;
    // Not when something opened over the page meanwhile: that would close.
    if (leaves && (ModalRoute.of(context)?.isCurrent ?? true)) {
      hostWorkspaceDone(context);
    }
  }

  /// Whether nothing chosen here would be lost. A page that says it is not sure
  /// can always be left, and one whose defaults are gone has nothing to send.
  bool get _mayLeave =>
      retryDefaultsSave != null ||
      newestDefaults == null ||
      !savingDefaults && _waiting.isEmpty;

  /// The defaults as the server now has them: a change made here is in, so
  /// it can be undone.
  void _showSaved(HostEventDefaultsState saved) {
    final change = _change;
    final preferences = saved.preferences;
    if (!_offerUndo || change == null || preferences == null) return;
    if (!change.isIn(preferences)) return;
    _offerUndo = false;
    final l10n = context.l10n;
    showCatchNotice(
      context,
      l10n.hostEventsDefaultsChanged(setting: change.setting.label(l10n)),
      dedupeKey: _undoNotice,
      actionLabel: change.before == change.after
          ? null
          : l10n.hostEventsDefaultsUndo,
      onAction: () => _undo(change),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final organizerId = widget.organizerId;
    final provider = hostEventDefaultsControllerProvider(organizerId);
    final defaults = ref.watch(provider);
    ref.listen(provider, (_, saved) => _showSaved(saved));
    // Defaults without a currency of their own are in the organizer's market
    // currency, as a new event is. Prices read in that currency, so the page
    // waits for the organizer while it first loads instead of showing the
    // catalog's currency. If the organizer can't be read, prices fall back to
    // the catalog's currency: the defaults stay editable, and a currency the
    // organizer saved still wins.
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(watchOrganizerProvider(organizerId)),
    );
    final organizer = read.value;
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value;
    // Without the organizer or the account the server alone decides.
    final member = organizer == null || uid == null
        ? null
        : ref.watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: uid),
            ),
          );
    final save = ref.watch(HostEventCommands.defaultsMutation);
    final canPrice = member?.has(OrganizerPermission.money) ?? true;
    return PopScope(
      // Text still in a field goes as the page is left, so a save on its way
      // ends first.
      canPop: _mayLeave,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _leaving = true;
          return;
        }
        // Undo works on this page only, so its offer leaves with it.
        ref
            .read(catchNoticeControllerProvider.notifier)
            .dismissByDedupeKey(_undoNotice);
      },
      child: CatchRoot(
        child: CatchScreen(
          key: const ValueKey<String>('host-event-defaults-screen'),
          topBar: CatchTopBar(
            variant: CatchTopBarVariant.tool,
            back: CatchTopBarBack(label: l10n.hostEventsBack),
            title: l10n.hostEventsDefaultsTitle,
            status: l10n.hostEventsDefaultsKicker,
          ),
          body: member != null && !member.has(OrganizerPermission.events)
              ? OrganizerLockedBody(
                  member: member,
                  permission: OrganizerPermission.events,
                )
              : HostEventDefaultsBody(
                  state: read.isLoading
                      ? const HostEventDefaultsState.loading()
                      : defaults.showing(_shown),
                  saving: savingDefaults,
                  saveError: failedMutationError(save),
                  venues: catchAsyncStateFromAsyncValue(
                    ref.watch(watchOrganizerEventVenuesProvider(organizerId)),
                  ).value,
                  marketCurrency: organizerMarketCurrency(organizer),
                  marketTimeZone: organizerMarketTimeZone(organizer),
                  canPrice: canPrice,
                  fallbackRefund: organizer
                      ?.hostDefaults
                      .eventPolicy
                      .cancellationPolicyId
                      .name,
                  policy: organizer == null
                      ? null
                      : OrganizerEventPolicyEditor(
                          key: ValueKey<String>(organizer.id),
                          organizer: organizer,
                          canPrice: canPrice,
                        ),
                  onChange: _changeDefaults,
                  onRetryUpdate: retryDefaultsSave,
                  onRetry: () => ref.invalidate(
                    managerEventSetupDefaultsViewProvider(organizerId),
                  ),
                ),
        ),
      ),
    );
  }
}
