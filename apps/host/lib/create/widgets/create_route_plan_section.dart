import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/create/create_event_form_keys.dart';
import 'package:catch_host_app/create/create_route_path_screen.dart';
import 'package:catch_host_app/create/widgets/create_optional_section.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/event_route_labels.dart';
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
class CreateRoutePlanSection extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final plan = this.plan;
    final locked = onChanged == null;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          title: l10n.hostsRouteEventPlanSectionTitle,
          children: [
            CatchSettingRow(
              key: CreateEventFormKeys.routePlanEnabled,
              title: l10n.hostsRouteEventPlanOptInTitle,
              support: l10n.hostsRouteEventPlanOptInBody,
              contractExemption:
                  'Controls optional routePlan presence; nested fields use generated bindings.',
              value: plan != null,
              onChanged: locked
                  ? null
                  : (on) => _changed(
                      on
                          ? (RouteEventPlan.defaultForActivity(activityKind) ??
                                RouteEventPlan.customWalk)
                          : null,
                    ),
            ),
            if (plan != null)
              CatchLinkRow(
                key: CreateEventFormKeys.routePath,
                title: l10n.hostsRouteEventPlanPathTitle,
                support: plan.path.length >= 2
                    ? l10n.hostsRouteEventPlanPathSummary(
                        count: plan.path.length,
                        distance: routeDistanceKmLabel(plan.pathDistanceMeters),
                      )
                    : l10n.hostsRouteEventPlanPathEmpty,
                onTap: locked ? null : () => _editPath(context, plan),
              ),
          ],
        ),
        if (plan != null)
          CreateOptionalSection(
            key: CreateEventFormKeys.routePlanSummary,
            title: l10n.hostsRouteEventPlanSummaryTitle,
            summary: [
              routeMovementLabel(l10n, plan.movementMode),
              routeGroupLabel(l10n, plan.groupStrategy),
              routeCadenceLabel(l10n, plan.stopCadence),
            ].join(' · '),
            child: CatchSection(
              title: l10n.hostsRouteEventPlanSummaryTitle,
              dividers: CatchSectionPlacement.none,
              children: [
                CatchChoiceField<RouteMovementMode>(
                  key: CreateEventFormKeys.routeMovement,
                  label: l10n.hostsRouteEventPlanMovementTitle,
                  value: plan.movementMode,
                  options: [
                    for (final value in RouteMovementMode.values)
                      CatchSelectionMenuItem(
                        value: value,
                        label: routeMovementLabel(l10n, value),
                      ),
                  ],
                  onChanged: locked
                      ? null
                      : (picked) =>
                            _changed(plan.copyWith(movementMode: picked!)),
                ),
                CatchChoiceField<RouteShape>(
                  key: CreateEventFormKeys.routeShape,
                  label: l10n.hostsRouteEventPlanShapeTitle,
                  value: plan.routeShape,
                  options: [
                    for (final value in RouteShape.values)
                      CatchSelectionMenuItem(
                        value: value,
                        label: routeShapeLabel(l10n, value),
                      ),
                  ],
                  onChanged: locked
                      ? null
                      : (picked) =>
                            _changed(plan.copyWith(routeShape: picked!)),
                ),
                CatchChoiceField<RouteGroupStrategy>(
                  key: CreateEventFormKeys.routeGroupStrategy,
                  label: l10n.hostsRouteEventPlanGroupTitle,
                  value: plan.groupStrategy,
                  options: [
                    for (final value in RouteGroupStrategy.values)
                      CatchSelectionMenuItem(
                        value: value,
                        label: routeGroupLabel(l10n, value),
                      ),
                  ],
                  onChanged: locked
                      ? null
                      : (picked) =>
                            _changed(plan.copyWith(groupStrategy: picked!)),
                ),
                CatchChoiceField<RouteStopCadence>(
                  key: CreateEventFormKeys.routeStopCadence,
                  label: l10n.hostsRouteEventPlanCadenceTitle,
                  value: plan.stopCadence,
                  options: [
                    for (final value in RouteStopCadence.values)
                      CatchSelectionMenuItem(
                        value: value,
                        label: routeCadenceLabel(l10n, value),
                      ),
                  ],
                  onChanged: locked
                      ? null
                      : (picked) =>
                            _changed(plan.copyWith(stopCadence: picked!)),
                ),
                CatchMultiChoiceField<RouteStopKind>(
                  key: CreateEventFormKeys.routeStopKinds,
                  label: l10n.hostsRouteEventPlanStopsTitle,

                  values: plan.stopKinds.toSet(),
                  options: [
                    for (final value in RouteStopKind.values)
                      CatchSelectionMenuItem(
                        value: value,
                        label: routeStopLabel(l10n, value),
                      ),
                  ],
                  onChanged: locked
                      ? null
                      : (picked) => _changed(
                          plan.copyWith(
                            stopKinds: RouteStopKind.values
                                .where(picked.contains)
                                .toList(growable: false),
                          ),
                        ),
                ),
                CatchMultiChoiceField<RouteRoleKind>(
                  key: CreateEventFormKeys.routeRoleKinds,
                  label: l10n.hostsRouteEventPlanRolesTitle,

                  values: plan.roleKinds.toSet(),
                  options: [
                    for (final value in RouteRoleKind.values)
                      CatchSelectionMenuItem(
                        value: value,
                        label: _roleLabel(l10n, value),
                      ),
                  ],
                  onChanged: locked
                      ? null
                      : (picked) => _changed(
                          plan.copyWith(
                            roleKinds: RouteRoleKind.values
                                .where(picked.contains)
                                .toList(growable: false),
                          ),
                        ),
                ),
                CatchMultiChoiceField<_PacePreset>(
                  key: CreateEventFormKeys.routePaceGroups,
                  label: l10n.hostsRouteEventPlanPaceGroupsTitle,
                  help: l10n.hostsRouteEventPlanPaceGroupsBody,
                  optional: true,
                  values: _selectedPacePresets(plan),
                  options: [
                    for (final value in _PacePreset.values)
                      CatchSelectionMenuItem(
                        value: value,
                        label: _pacePresetLabel(l10n, value),
                      ),
                  ],
                  onChanged: locked
                      ? null
                      : (picked) => _changed(
                          plan.copyWith(
                            paceGroups: _paceGroupsFor(l10n, picked),
                          ),
                        ),
                ),
                CatchChoiceField<RouteLiveTrackingMode>(
                  key: CreateEventFormKeys.routeLiveTracking,
                  label: l10n.hostsRouteEventPlanTrackingTitle,
                  value: plan.liveTrackingPolicy.mode,
                  options: [
                    for (final value in RouteLiveTrackingMode.values)
                      CatchSelectionMenuItem(
                        value: value,
                        label: _trackingLabel(l10n, value),
                      ),
                  ],
                  help: l10n.hostsRouteEventPlanTrackingBody,
                  onChanged: locked
                      ? null
                      : (picked) => _changed(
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
          ),
      ],
    );
  }

  void _changed(RouteEventPlan? plan) => onChanged?.call(plan);

  Future<void> _editPath(BuildContext context, RouteEventPlan plan) async {
    final path = await Navigator.of(context).push<List<RoutePoint>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => CreateRoutePathScreen(
          initialCenter: initialCenter,
          initialPath: plan.path,
          enableNetworkTiles: enableNetworkTiles,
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

  List<RoutePaceGroup> _paceGroupsFor(
    AppLocalizations l10n,
    Set<_PacePreset> selection,
  ) {
    return _PacePreset.values
        .where(selection.contains)
        .map(
          (value) => RoutePaceGroup(
            id: value.name,
            label: _pacePresetLabel(l10n, value),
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

  String _pacePresetLabel(AppLocalizations l10n, _PacePreset value) =>
      switch (value) {
        _PacePreset.social => l10n.hostsRouteEventPlanPaceSocial,
        _PacePreset.steady => l10n.hostsRouteEventPlanPaceSteady,
        _PacePreset.fast => l10n.hostsRouteEventPlanPaceFast,
      };

  String _trackingLabel(
    AppLocalizations l10n,
    RouteLiveTrackingMode value,
  ) => switch (value) {
    RouteLiveTrackingMode.disabled => l10n.hostsRouteEventPlanTrackingDisabled,
    RouteLiveTrackingMode.hostOnly => l10n.hostsRouteEventPlanTrackingHostOnly,
    RouteLiveTrackingMode.authorizedOperators =>
      l10n.hostsRouteEventPlanTrackingOperators,
  };

  String _roleLabel(AppLocalizations l10n, RouteRoleKind value) =>
      switch (value) {
        RouteRoleKind.routeLead => l10n.hostsRouteEventPlanRoleLead,
        RouteRoleKind.sweep => l10n.hostsRouteEventPlanRoleSweep,
        RouteRoleKind.pacer => l10n.hostsRouteEventPlanRolePacer,
        RouteRoleKind.stopHost => l10n.hostsRouteEventPlanRoleStopHost,
        RouteRoleKind.marshal => l10n.hostsRouteEventPlanRoleMarshal,
        RouteRoleKind.photographer => l10n.hostsRouteEventPlanRolePhotographer,
      };
}
