import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';

/// The format colour each brand colour a planner picks is drawn in.
CatchFormat programBrandFormat(ProgramBrandColor color) => switch (color) {
  ProgramBrandColor.rani => CatchFormat.nightsOut,
  ProgramBrandColor.marigold => CatchFormat.dinner,
  ProgramBrandColor.mehendi => CatchFormat.courts,
  ProgramBrandColor.rose => CatchFormat.games,
  ProgramBrandColor.haldi => CatchFormat.run,
};

/// The solid block colour of a program's tile and headers.
CatchSurfaceColor programBrandSurface(ProgramBrandColor color) =>
    programFormatSurface(programBrandFormat(color));

/// The solid block colour of a page drawn in [format]; the standard one for
/// a page with none.
CatchSurfaceColor programFormatSurface(CatchFormat? format) =>
    CatchSurfaceColor.values.byName(
      (format ?? programBrandFormat(ProgramBranding.standard.color)).name,
    );

/// The colour a program's own pages are drawn in; the standard one until the
/// program is read.
CatchFormat programFormat(OrganizerProgramSettings? program) =>
    programBrandFormat((program?.branding ?? ProgramBranding.standard).color);
