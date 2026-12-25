import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_travel_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_travel_controller.g.dart';

/// Travel across every pickup point: the program, the arrivals roster,
/// the transport plan (a callable) and the trips, the arrivals and trips
/// through listeners.
@riverpod
HostProgramTravelState hostProgramTravelController(Ref ref, String programId) {
  final program = ref.watch(hostProgramControllerProvider(programId));
  final roster = catchAsyncStateFromAsyncValue(
    ref.watch(programArrivalsStreamProvider(programId, null)),
  );
  final plan = catchAsyncStateFromAsyncValue(
    ref.watch(programTransportPlanProvider(programId, null)),
  );
  final trips = catchAsyncStateFromAsyncValue(
    ref.watch(programTripsStreamProvider(programId)),
  );
  return HostProgramTravelState(
    program: program,
    roster: roster.value,
    plan: plan.value,
    trips: trips.value,
    planError: plan.hasData ? null : plan.error,
    error: roster.error,
  );
}

/// The reads a travel refresh invalidates.
List<ProviderOrFamily> hostProgramTravelReads(String programId) => [
  ...hostProgramReads(programId),
  programArrivalsStreamProvider(programId, null),
  programTransportPlanProvider(programId, null),
  programTripsStreamProvider(programId),
];
