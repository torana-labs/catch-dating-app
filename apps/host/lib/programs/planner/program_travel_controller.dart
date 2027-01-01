import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_travel_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_travel_controller.g.dart';

/// Travel across every pickup point: the program, the arrivals roster, each
/// hotel's departures, the transport plan (a callable), the trips and the car
/// companies, all but the plan through listeners.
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
  final vendors = catchAsyncStateFromAsyncValue(
    ref.watch(programVendorsStreamProvider(programId)),
  );
  final departures = [
    for (final hotel in program.detail?.hotels ?? const <ProgramHotel>[])
      catchAsyncStateFromAsyncValue(
        ref.watch(programDeparturesStreamProvider(programId, hotel.hotelId)),
      ),
  ];
  final departuresError = departures
      .where((read) => !read.hasData)
      .map((read) => read.error)
      .nonNulls
      .firstOrNull;
  return HostProgramTravelState(
    program: program,
    roster: roster.value,
    plan: plan.value,
    trips: trips.value,
    vendors: vendors.value?.where((vendor) => vendor.active).toList(),
    vendorsError: vendors.hasData ? null : vendors.error,
    planError: plan.hasData ? null : plan.error,
    departures:
        program.detail == null || departures.any((read) => !read.hasData)
        ? null
        : [for (final read in departures) ...read.value!.rows],
    departuresError: departuresError,
    error: roster.error,
    failure: ref.watch(hostProgramTravelFailuresProvider(programId)),
  );
}

/// What the last change on Travel could not save, until the next try.
@riverpod
class HostProgramTravelFailures extends _$HostProgramTravelFailures {
  @override
  HostProgramTravelFailure? build(String programId) => null;

  /// A command from [part] starts ([message] is null) or failed.
  void report(HostProgramTravelPart part, String? message) =>
      state = message == null ? null : (part: part, message: message);
}

/// The reads a travel refresh invalidates.
List<ProviderOrFamily> hostProgramTravelReads(String programId) => [
  ...hostProgramReads(programId),
  programArrivalsStreamProvider(programId, null),
  programTransportPlanProvider(programId, null),
  // Every hotel's.
  programDeparturesStreamProvider,
  programTripsStreamProvider(programId),
  programVendorsStreamProvider(programId),
];
