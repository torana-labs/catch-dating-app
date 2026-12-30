import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary_policy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A staff read as its screen shows it.
///
/// Staff work where the signal comes and goes, so what was already read stays
/// up when reading it again fails. The one exception is a failure that says
/// this person may no longer see it: their access ended or they signed out,
/// and the rows go with it.
CatchAsyncState<T> staffReadState<T>(AsyncValue<T> value) {
  final state = catchAsyncStateFromAsyncValue(value);
  return _endsAccess(state.error)
      ? CatchAsyncState<T>.error(state.error, state.stackTrace)
      : state;
}

/// The same rule for a screen that shows its read through a
/// `CatchAsyncBoundary`.
Set<CatchAsyncBoundaryMode> staffRetainedData(AsyncValue<Object?> value) =>
    _endsAccess(value.error)
    ? const {}
    : const {CatchAsyncBoundaryMode.refresh, CatchAsyncBoundaryMode.error};

bool _endsAccess(Object? error) =>
    error is PermissionException || error is SignInRequiredException;
