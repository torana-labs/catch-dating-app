import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// One meaning per tone (docs/ui_rules.md R8): pink is new, indigo is on its
/// way, green is good. Yellow would say a response needs fixing.
void main() {
  test('where a response stands has one tone each', () {
    expect(
      {
        for (final status in HostApplicationReviewStatus.values)
          status: hostFormReviewTone(status),
      },
      {
        HostApplicationReviewStatus.submitted: CatchBadgeTone.social,
        HostApplicationReviewStatus.inReview: CatchBadgeTone.info,
        HostApplicationReviewStatus.approved: CatchBadgeTone.success,
        HostApplicationReviewStatus.waitlisted: CatchBadgeTone.info,
        HostApplicationReviewStatus.declined: CatchBadgeTone.neutral,
        HostApplicationReviewStatus.withdrawn: CatchBadgeTone.neutral,
      },
    );
  });
}
