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
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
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

  /// What was chosen here and the server has not shown back yet. The page
  /// shows it at once, and it is sent as soon as no other save is on its way.
  final _chosen = <HostEventDefault, Object?>{};

  /// The defaults the last save was made from. The next one waits until they
  /// have moved on, because every save names the version it changes.
  ManagerEventSetupPreferences? _sentFrom;
  Map<HostEventDefault, Object?> _sent = const {};

  ManagerEventSetupPreferences? get _saved => ref
      .read(hostEventDefaultsControllerProvider(widget.organizerId))
      .preferences;

  ManagerEventSetupPreferences _withChosen(
    ManagerEventSetupPreferences saved,
  ) => _chosen.entries.fold(
    saved,
    (shown, chosen) => chosen.key.restore(shown, chosen.value),
  );

  void _changeDefaults(ManagerEventSetupPreferences next) {
    final saved = _saved;
    if (saved == null) return;
    final change = HostEventDefaultChange.between(
      _withChosen(saved),
      next,
      last: _change,
    );
    if (change == null) return;
    _change = change;
    _offerUndo = true;
    setState(() => _chosen[change.setting] = change.after);
    _sendChosen();
  }

  void _undo(HostEventDefaultChange change) {
    final saved = mounted ? _saved : null;
    final back = saved == null ? null : change.undo(_withChosen(saved));
    if (back == null) return;
    _change = null;
    _offerUndo = false;
    setState(() => _chosen[change.setting] = change.before);
    _sendChosen();
  }

  void _sendChosen() {
    final saved = _saved;
    if (saved == null || savingDefaults || retryDefaultsSave != null) return;
    if (identical(saved, _sentFrom)) return;
    // What went through is the server's to show, even where it changed it.
    _chosen.removeWhere(
      (setting, value) =>
          setting.of(saved) == value ||
          _sent.containsKey(setting) && _sent[setting] == value,
    );
    _sent = const {};
    if (_chosen.isNotEmpty && saveDefaults(_withChosen(saved))) {
      _sentFrom = saved;
      _sent = {..._chosen};
    }
  }

  @override
  void defaultsSaveEnded({required bool saved}) {
    if (saved) {
      _sendChosen();
    } else if (retryDefaultsSave == null) {
      // Nothing waits for Retry, so the next change sends this one too.
      _sentFrom = null;
      _sent = const {};
    }
  }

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
      dedupeKey: 'event-defaults-changed',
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
    ref.listen(provider, (_, saved) {
      _showSaved(saved);
      _sendChosen();
    });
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
    return CatchRoot(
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
                    : defaults.showing(_withChosen),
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
    );
  }
}
