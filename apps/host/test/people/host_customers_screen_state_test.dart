import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_definition.dart';
import 'package:catch_host_app/people/host_customers_controller.dart';
import 'package:catch_host_app/people/host_customers_screen_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('customer filters map to explainable organizer segments', () {
    expect(
      hostAudienceSegmentForCustomerFilter(HostCustomerFilter.reliable),
      HostAudienceSegment.reliableAttendee,
    );
    expect(
      hostAudienceSegmentForCustomerFilter(HostCustomerFilter.attended),
      HostAudienceSegment.pastAttendee,
    );
    expect(
      hostAudienceSegmentForCustomerFilter(
        HostCustomerFilter.highImpactAdvocate,
      ),
      HostAudienceSegment.highImpactAdvocate,
    );
    expect(
      hostAudienceSegmentForCustomerFilter(
        HostCustomerFilter.whatsappReachable,
      ),
      HostAudienceSegment.whatsappReachable,
    );
    expect(
      HostCustomerFilter.values
          .where((filter) => filter != HostCustomerFilter.all)
          .every(
            (filter) => hostAudienceSegmentForCustomerFilter(filter) != null,
          ),
      isTrue,
    );
    expect(
      HostAudienceSegment.values.every(
        (segment) =>
            hostAudienceSegmentForCustomerFilter(
              hostCustomerFilterForAudienceSegment(segment),
            ) ==
            segment,
      ),
      isTrue,
    );
  });

  test('campaign audience definitions require a scoped customer selection', () {
    expect(hostSavedAudienceDefinitionForCustomerSelection(), isNull);

    final computed = hostSavedAudienceDefinitionForCustomerSelection(
      filter: HostCustomerFilter.atRisk,
    );
    expect(
      computed?.predicates.single,
      isA<HostSavedAudienceComputedSegment>(),
    );

    final attended = hostSavedAudienceDefinitionForCustomerSelection(
      filter: HostCustomerFilter.attended,
    );
    final attendancePredicate =
        attended?.predicates.single as HostSavedAudienceAttendanceCount?;
    expect(
      attendancePredicate?.operator,
      HostSavedAudienceAttendanceOperator.atLeast,
    );
    expect(attendancePredicate?.eventCount, 1);

    final manual = hostSavedAudienceDefinitionForCustomerSelection(
      manualTag: const HostCustomerManualTag(
        tagId: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        label: 'Brings friends',
      ),
    );
    expect(manual?.predicates.single, isA<HostSavedAudienceManualTag>());
  });

  test('combined selection survives saved audience serialization', () {
    final definition = hostSavedAudienceDefinitionForCustomerSelection(
      filters: {
        HostCustomerFilter.repeat,
        HostCustomerFilter.firstTime,
        HostCustomerFilter.reliable,
      },
      manualTags: [HostCustomerManualTag(tagId: 'a' * 32, label: 'VIP')],
    )!;
    final json = definition.toJson();
    expect(HostSavedAudienceDefinition.fromMap(json).toJson(), json);
    expect((json['predicates']! as List).single, {
      'kind': 'directoryFilters',
      'segmentIds': [
        'first_time_attendee',
        'reliable_attendee',
        'repeat_attendee',
      ],
      'manualTagIds': ['a' * 32],
    });
  });
}
