import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_route_path_screen.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/event_route_labels.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Navigator;

enum _PacePreset { social, steady, fast }

/// A moving event's route plan, on its own switch: how people move, the
/// route's shape, how the group stays together, the stops and their
/// cadence, the crew roles, the drawn path, pace groups and live tracking.
///
/// Runs, walks, crawls, rides and custom moving events share these
/// controls; the activity only supplies a starting preset. It reads [plan]
/// and reports every change through [onChanged]; Draw the route opens
/// [CreateRoutePathScreen].
class CreateRoutePlanSection extends StatefulWidget {
  const CreateRoutePlanSection({
    super.key,
    required this.activityKind,
    required this.plan,
    required this.onChanged,
    required this.initialCenter,
    this.enableNetworkTiles = true,
  });

  final ActivityKind activityKind;
  final RouteEventPlan? plan;

  /// Null leaves the plan as it is.
  final ValueChanged<RouteEventPlan?>? onChanged;

  /// Where the route map opens before a path is drawn.
  final LocationCoordinate initialCenter;

  /// False draws the map's no-network fallback (previews and captures).
  final bool enableNetworkTiles;

  @override
  State<CreateRoutePlanSection> createState() => _CreateRoutePlanSectionState();
}

class _CreateRoutePlanSectionState extends State<CreateRoutePlanSection> {
  /// Whether the fields are in view; the row sums them up.
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final accent = ActivityPalette.resolve(context, widget.activityKind).accent;
    final box = CatchSection(
      title: context.l10n.hostsRouteEventPlanSectionTitle,
      children: [
        CatchField.toggle(
          copy: catchFieldCopy(context.l10n),
          key: CreateEventFormKeys.routePlanEnabled,
          title: context.l10n.hostsRouteEventPlanOptInTitle,
          body: context.l10n.hostsRouteEventPlanOptInBody,
          contractExemption:
              'Controls optional routePlan presence; nested fields use generated bindings.',
          value: plan != null,
          onChanged: (enabled) => _changed(
            enabled
                ? (RouteEventPlan.defaultForActivity(widget.activityKind) ??
                      RouteEventPlan.customWalk)
                : null,
          ),
          icon: CatchIcons.route,
          iconColor: accent,
        ),
        if (plan != null)
          CatchField.control(
            copy: catchFieldCopy(context.l10n),
            key: CreateEventFormKeys.routePlanSummary,
            title: context.l10n.hostsRouteEventPlanSummaryTitle,
            body: [
              routeMovementLabel(context.l10n, plan.movementMode),
              routeGroupLabel(context.l10n, plan.groupStrategy),
              routeCadenceLabel(context.l10n, plan.stopCadence),
            ].join(' · '),
            contractExemption:
                'Disclosure for nested routePlan fields with generated bindings.',
            icon: CatchIcons.route,
            iconColor: accent,
            // The fields open under the box, where they need none.
            disclosureMode: _open
                ? CatchFieldMode.controlledExpanded
                : CatchFieldMode.controlledCollapsed,
            onOpenChanged: (open) => setState(() => _open = open),
            child: const SizedBox.shrink(),
          ),
      ],
    );
    if (plan == null || !_open) return box;
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        box,
        CatchSection(
          children: [
            CatchChoiceField<RouteMovementMode>(
              key: CreateEventFormKeys.routeMovement,
              label: context.l10n.hostsRouteEventPlanMovementTitle,
              value: plan.movementMode,
              options: [
                for (final value in RouteMovementMode.values)
                  CatchSelectionMenuItem(
                    value: value,
                    label: routeMovementLabel(context.l10n, value),
                  ),
              ],
              onChanged: (picked) =>
                  _changed(plan.copyWith(movementMode: picked!)),
            ),
            CatchChoiceField<RouteShape>(
              key: CreateEventFormKeys.routeShape,
              label: context.l10n.hostsRouteEventPlanShapeTitle,
              value: plan.routeShape,
              options: [
                for (final value in RouteShape.values)
                  CatchSelectionMenuItem(
                    value: value,
                    label: routeShapeLabel(context.l10n, value),
                  ),
              ],
              onChanged: (picked) =>
                  _changed(plan.copyWith(routeShape: picked!)),
            ),
            CatchChoiceField<RouteGroupStrategy>(
              key: CreateEventFormKeys.routeGroupStrategy,
              label: context.l10n.hostsRouteEventPlanGroupTitle,
              value: plan.groupStrategy,
              options: [
                for (final value in RouteGroupStrategy.values)
                  CatchSelectionMenuItem(
                    value: value,
                    label: routeGroupLabel(context.l10n, value),
                  ),
              ],
              onChanged: (picked) =>
                  _changed(plan.copyWith(groupStrategy: picked!)),
            ),
            CatchChoiceField<RouteStopCadence>(
              key: CreateEventFormKeys.routeStopCadence,
              label: context.l10n.hostsRouteEventPlanCadenceTitle,
              value: plan.stopCadence,
              options: [
                for (final value in RouteStopCadence.values)
                  CatchSelectionMenuItem(
                    value: value,
                    label: routeCadenceLabel(context.l10n, value),
                  ),
              ],
              onChanged: (picked) =>
                  _changed(plan.copyWith(stopCadence: picked!)),
            ),
            CatchMultiChoiceField<RouteStopKind>(
              key: CreateEventFormKeys.routeStopKinds,
              label: context.l10n.hostsRouteEventPlanStopsTitle,
              values: plan.stopKinds.toSet(),
              options: [
                for (final value in RouteStopKind.values)
                  CatchSelectionMenuItem(
                    value: value,
                    label: routeStopLabel(context.l10n, value),
                  ),
              ],
              onChanged: (selection) => _changed(
                plan.copyWith(
                  stopKinds: RouteStopKind.values
                      .where(selection.contains)
                      .toList(growable: false),
                ),
              ),
            ),
            CatchMultiChoiceField<RouteRoleKind>(
              key: CreateEventFormKeys.routeRoleKinds,
              label: context.l10n.hostsRouteEventPlanRolesTitle,
              values: plan.roleKinds.toSet(),
              options: [
                for (final value in RouteRoleKind.values)
                  CatchSelectionMenuItem(
                    value: value,
                    label: _roleLabel(context, value),
                  ),
              ],
              onChanged: (selection) => _changed(
                plan.copyWith(
                  roleKinds: RouteRoleKind.values
                      .where(selection.contains)
                      .toList(growable: false),
                ),
              ),
            ),
            CatchControlField(
              key: CreateEventFormKeys.routePath,
              label: context.l10n.hostsRouteEventPlanPathTitle,
              help: plan.path.length >= 2
                  ? context.l10n.hostsRouteEventPlanPathSummary(
                      count: plan.path.length,
                      distance: routeDistanceKmLabel(plan.pathDistanceMeters),
                    )
                  : context.l10n.hostsRouteEventPlanPathEmpty,
              child: CatchStack(
                direction: CatchStackDirection.row,
                children: [
                  CatchButton(
                    key: const ValueKey<String>('create-route-path-open'),
                    label: context.l10n.hostsRouteEventPlanPathAction,
                    variant: CatchButtonVariant.secondary,
                    onPressed: widget.onChanged == null
                        ? null
                        : () => _editPath(plan),
                  ),
                ],
              ),
            ),
            CatchMultiChoiceField<_PacePreset>(
              key: CreateEventFormKeys.routePaceGroups,
              label: context.l10n.hostsRouteEventPlanPaceGroupsTitle,
              help: context.l10n.hostsRouteEventPlanPaceGroupsBody,
              optional: true,
              values: _selectedPacePresets(plan),
              options: [
                for (final value in _PacePreset.values)
                  CatchSelectionMenuItem(
                    value: value,
                    label: _pacePresetLabel(context, value),
                  ),
              ],
              onChanged: (selection) => _changed(
                plan.copyWith(paceGroups: _paceGroupsFor(selection)),
              ),
            ),
            CatchChoiceField<RouteLiveTrackingMode>(
              key: CreateEventFormKeys.routeLiveTracking,
              label: context.l10n.hostsRouteEventPlanTrackingTitle,
              value: plan.liveTrackingPolicy.mode,
              options: [
                for (final value in RouteLiveTrackingMode.values)
                  CatchSelectionMenuItem(
                    value: value,
                    label: _trackingLabel(context, value),
                  ),
              ],
              help: context.l10n.hostsRouteEventPlanTrackingBody,
              onChanged: (picked) => _changed(
                plan.copyWith(
                  liveTrackingPolicy: RouteLiveTrackingPolicy(
                    mode: picked!,
                    staleAfterSeconds: 120,
                    retentionMinutes: 60,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _changed(RouteEventPlan? plan) => widget.onChanged?.call(plan);

  Future<void> _editPath(RouteEventPlan plan) async {
    if (widget.onChanged == null) return;
    final path = await Navigator.of(context).push<List<RoutePoint>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => CreateRoutePathScreen(
          initialCenter: widget.initialCenter,
          initialPath: plan.path,
          enableNetworkTiles: widget.enableNetworkTiles,
        ),
      ),
    );
    if (path != null) _changed(plan.copyWith(path: path));
  }

  Set<_PacePreset> _selectedPacePresets(RouteEventPlan plan) => plan.paceGroups
      .map(
        (group) => _PacePreset.values.where((value) => value.name == group.id),
      )
      .expand((values) => values)
      .toSet();

  List<RoutePaceGroup> _paceGroupsFor(Set<_PacePreset> selection) {
    return _PacePreset.values
        .where(selection.contains)
        .map(
          (value) => RoutePaceGroup(
            id: value.name,
            label: _pacePresetLabel(context, value),
            sortOrder: value.index,
            targetPaceSecondsPerKm: switch (value) {
              _PacePreset.social => 450,
              _PacePreset.steady => 360,
              _PacePreset.fast => 300,
            },
          ),
        )
        .toList(growable: false);
  }

  String _pacePresetLabel(BuildContext context, _PacePreset value) =>
      switch (value) {
        _PacePreset.social => context.l10n.hostsRouteEventPlanPaceSocial,
        _PacePreset.steady => context.l10n.hostsRouteEventPlanPaceSteady,
        _PacePreset.fast => context.l10n.hostsRouteEventPlanPaceFast,
      };

  String _trackingLabel(BuildContext context, RouteLiveTrackingMode value) =>
      switch (value) {
        RouteLiveTrackingMode.disabled =>
          context.l10n.hostsRouteEventPlanTrackingDisabled,
        RouteLiveTrackingMode.hostOnly =>
          context.l10n.hostsRouteEventPlanTrackingHostOnly,
        RouteLiveTrackingMode.authorizedOperators =>
          context.l10n.hostsRouteEventPlanTrackingOperators,
      };

  String _roleLabel(BuildContext context, RouteRoleKind value) =>
      switch (value) {
        RouteRoleKind.routeLead => context.l10n.hostsRouteEventPlanRoleLead,
        RouteRoleKind.sweep => context.l10n.hostsRouteEventPlanRoleSweep,
        RouteRoleKind.pacer => context.l10n.hostsRouteEventPlanRolePacer,
        RouteRoleKind.stopHost => context.l10n.hostsRouteEventPlanRoleStopHost,
        RouteRoleKind.marshal => context.l10n.hostsRouteEventPlanRoleMarshal,
        RouteRoleKind.photographer =>
          context.l10n.hostsRouteEventPlanRolePhotographer,
      };
}
