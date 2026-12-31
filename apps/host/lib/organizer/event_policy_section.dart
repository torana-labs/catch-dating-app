import 'package:catch_host_app/organizer/edit/host_organizer_defaults_saver.dart';
import 'package:catch_host_app/organizer/edit/host_organizer_edit_controller.dart';
import 'package:catch_host_app/organizer/edit/organizer_host_defaults_step.dart'
    show OrganizerPolicyDefaultsCard;
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_organizers/domain/update_organizer_patch.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The policy editor for one loaded organizer. It holds the defaults saver
/// while the policy is open, so the screen keys it by organizer id and a new
/// organizer starts a new saver.
class OrganizerEventPolicyEditor extends ConsumerStatefulWidget {
  const OrganizerEventPolicyEditor({
    super.key,
    required this.organizer,
    this.canPrice = true,
  });

  final Organizer organizer;

  /// Whether this account may change prices.
  final bool canPrice;

  @override
  ConsumerState<OrganizerEventPolicyEditor> createState() =>
      _OrganizerEventPolicyEditorState();
}

class _OrganizerEventPolicyEditorState
    extends ConsumerState<OrganizerEventPolicyEditor> {
  late final HostOrganizerDefaultsSaver _saver = HostOrganizerDefaultsSaver(
    initial: widget.organizer.hostDefaults,
    writer: (defaults) =>
        HostOrganizerEditController.updateOrganizerMutation.run(
          ref,
          (tx) => tx
              .get(hostOrganizerEditControllerProvider)
              .updateOrganizer(
                organizerId: widget.organizer.id,
                patch: UpdateOrganizerPatch(hostDefaults: defaults),
              ),
        ),
    errorMessageFor: (error) => appErrorMessage(
      error,
      l10n: context.l10n,
      context: AppErrorContext.organizer,
    ),
  )..addListener(_changed);

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant OrganizerEventPolicyEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _saver.reconcile(widget.organizer.hostDefaults);
  }

  @override
  void dispose() {
    _saver
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OrganizerEventPolicySection(
    city: widget.organizer.location,
    defaults: _saver.optimistic,
    canPrice: widget.canPrice,
    errorMessage: _saver.errorMessage,
    onChanged: _saver.apply,
  );
}

/// Who can come to a new event: the main activity, admission and ages,
/// through the shared policy card. A failed save says why under it.
class OrganizerEventPolicySection extends StatelessWidget {
  const OrganizerEventPolicySection({
    super.key,
    required this.city,
    required this.defaults,
    required this.onChanged,
    this.canPrice = true,
    this.errorMessage,
  });

  /// The organizer city, as its market id.
  final String city;
  final OrganizerHostDefaults defaults;
  final ValueChanged<OrganizerHostDefaultsUpdate> onChanged;

  /// Whether this account may change prices; without it the card leaves out
  /// demand pricing.
  final bool canPrice;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) => CatchStack(
    gap: CatchStackGap.g8,
    children: [
      OrganizerPolicyDefaultsCard(
        key: const ValueKey<String>('event-policy-card'),
        defaults: defaults.eventPolicy,
        currencyCode: currencyCodeForCityName(city),
        canPrice: canPrice,
        activityKind: defaults.primaryActivityKind,
        onActivityChanged: (kind) => onChanged(
          (current) => organizerDefaultsWithActivity(current, kind),
        ),
        onChanged: (update) => onChanged(
          (current) =>
              current.copyWith(eventPolicy: update(current.eventPolicy)),
        ),
      ),
      if (errorMessage case final message?)
        CatchNotice.inline(
          key: const ValueKey<String>('event-policy-error'),
          tone: CatchNoticeTone.danger,
          body: message,
        ),
    ],
  );
}

/// [defaults] with [activity] as the main activity, added to the activities
/// the organizer runs when it was not one already.
OrganizerHostDefaults organizerDefaultsWithActivity(
  OrganizerHostDefaults defaults,
  ActivityKind activity,
) => defaults.copyWith(
  primaryActivityKind: activity,
  supportedActivityKinds:
      defaults.effectiveSupportedActivityKinds.contains(activity)
      ? defaults.supportedActivityKinds
      : [...defaults.supportedActivityKinds, activity],
);
