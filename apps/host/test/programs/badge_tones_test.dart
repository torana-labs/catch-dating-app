import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_host_app/organizer/sales_body.dart';
import 'package:catch_host_app/people/parts/people_person_row.dart';
import 'package:catch_host_app/programs/planner/parts/program_reply_badge.dart';
import 'package:catch_host_app/programs/planner/program_reconcile_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_trips_body.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_payments/domain/host_sales.dart';
import 'package:catch_programmes/domain/program_bill_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/programs/planner_fixtures.dart';

/// One meaning per tone (docs/ui_rules.md R8). Yellow asks the host to look;
/// pink is new; red is failed or stopped; a plain fact has no color.
void main() {
  final l10n = AppLocalizationsEn();

  test('an answer is a fact: only yes is good news', () {
    expect(
      {
        for (final reply in HostProgramReply.values)
          reply: programReplyBadge(l10n, reply).tone,
      },
      {
        HostProgramReply.coming: CatchBadgeTone.success,
        HostProgramReply.maybe: CatchBadgeTone.neutral,
        HostProgramReply.declined: CatchBadgeTone.neutral,
        HostProgramReply.noReply: CatchBadgeTone.neutral,
        HostProgramReply.notInvited: CatchBadgeTone.neutral,
      },
    );
    expect(
      programReplyBadge(l10n, HostProgramReply.noReply).emphasis,
      CatchBadgeEmphasis.outline,
      reason: 'still waiting',
    );
  });

  test('a canceled trip is red and a voided one a plain fact', () {
    final tones = {
      for (final status in TransportTripStatus.values)
        if (status != TransportTripStatus.enRoute)
          status: programTripStatusTone(status),
    };
    expect(tones, {
      TransportTripStatus.arrived: CatchBadgeTone.success,
      TransportTripStatus.voided: CatchBadgeTone.neutral,
      TransportTripStatus.cancelled: CatchBadgeTone.danger,
    });
    CatchBadgeTone onTheRoad({required bool late}) => programTripBadge(
      l10n,
      plannerTrips.trips.firstWhere(
        (trip) =>
            trip.status == TransportTripStatus.enRoute &&
            programTripNeedsLook(trip, plannerNow) == late,
      ),
      plannerNow,
    ).tone;
    expect(onTheRoad(late: false), CatchBadgeTone.info);
    expect(onTheRoad(late: true), CatchBadgeTone.warning);
  });

  test('a bill asks for a look only where something is off', () {
    expect(
      {
        for (final check in ProgramBillCheck.values)
          check: hostProgramBillBadge(l10n, check).tone,
      },
      {
        ProgramBillCheck.matches: CatchBadgeTone.success,
        ProgramBillCheck.amountDiffers: CatchBadgeTone.warning,
        ProgramBillCheck.noRate: CatchBadgeTone.neutral,
        ProgramBillCheck.noTrip: CatchBadgeTone.warning,
        ProgramBillCheck.voided: CatchBadgeTone.warning,
        ProgramBillCheck.duplicate: CatchBadgeTone.warning,
      },
    );
  });

  test('new people are pink, and a regular drifting away is yellow', () {
    CatchBadgeTone? tone(HostAudienceSegment segment) =>
        peoplePersonBadge(l10n, {segment})?.tone;
    expect(tone(HostAudienceSegment.newToOrganizer), CatchBadgeTone.social);
    expect(tone(HostAudienceSegment.lapsedRegular), CatchBadgeTone.warning);
    expect(tone(HostAudienceSegment.regular), CatchBadgeTone.success);
  });

  test('a partly refunded sale is settled', () {
    expect(
      hostSaleBadge(l10n, HostSaleStatus.partRefunded)?.tone,
      CatchBadgeTone.neutral,
    );
  });
}
