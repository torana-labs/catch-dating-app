import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_format.g.dart';

/// The color the planner picked for [programId], for a page that reads its
/// own view rather than the program.
///
/// The color only adds a detail, so the page shows the default color while
/// the program loads and also when that read fails. The page's own content
/// reads carry its loading and failed states.
@riverpod
CatchFormat hostProgramFormat(Ref ref, String programId) {
  final detail = catchAsyncStateFromAsyncValue(
    ref.watch(organizerProgramDetailProvider(programId)),
  );
  return programFormat(detail.value?.program);
}
