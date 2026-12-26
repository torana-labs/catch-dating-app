import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_format.g.dart';

/// The color the planner picked for [programId], for a page that reads its
/// own view rather than the program. The program page underneath already
/// holds this read; until it lands the page shows the default color.
@riverpod
CatchFormat hostProgramFormat(Ref ref, String programId) => programFormat(
  ref.watch(
    organizerProgramDetailProvider(
      programId,
    ).select((detail) => detail.value?.program),
  ),
);
