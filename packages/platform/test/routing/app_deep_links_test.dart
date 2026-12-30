import 'package:catch_kernel/brand.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

  group('AppDeepLinks', () {
    test("shares an organizer's own address on the website", () {
      expect(
        AppDeepLinks.organizer(
          'AbC123',
          publicPath: '/organizers/next-proof/',
        ).toString(),
        '${Brand.webOrigin}/organizers/next-proof/',
      );
    });

    test('shares the record id until the organizer has an address', () {
      for (final publicPath in [null, '', '/host/next-proof/', 'next-proof']) {
        expect(
          AppDeepLinks.organizer('AbC123', publicPath: publicPath).toString(),
          '${Brand.webOrigin}/organizers/AbC123/',
        );
      }
    });

    test("the judge's page and the big screen are website pages", () {
      expect(
        AppDeepLinks.eventJudge('event-1').toString(),
        '${Brand.webOrigin}/judge/event-1/',
      );
      expect(
        AppDeepLinks.eventScreen(
          eventId: 'event-1',
          token: 'secret',
        ).toString(),
        '${Brand.webOrigin}/screen/event-1/secret/',
      );
    });

    test('a team invite is the event page with the team in it', () {
      expect(
        AppDeepLinks.eventTeam(
          eventId: 'event-1',
          entryId: 'team-1',
        ).toString(),
        '${Brand.webOrigin}/events/event-1/?team=team-1',
      );
      expect(
        AppDeepLinks.inAppEventPath(
          organizerId: 'organizer-1',
          eventId: 'event-1',
          inviteCode: 'CODE',
          entryId: 'team-1',
          appRole: AppRole.consumer,
        ),
        '/organizers/organizer-1/events/event-1?invite=CODE&team=team-1',
      );
    });

    test("shares the event page's own address, with its invite", () {
      expect(
        AppDeepLinks.event(eventId: 'event-1').toString(),
        '${Brand.webOrigin}/events/event-1/',
      );
      expect(
        AppDeepLinks.event(
          eventId: 'event-1',
          inviteCode: ' CODE ',
          inviteLinkId: 'link-1',
        ).toString(),
        '${Brand.webOrigin}/events/event-1/?invite=CODE&il=link-1',
      );
    });

    test('encodes route parameter values as path segments', () {
      expect(
        AppDeepLinks.organizer('club with spaces').toString(),
        '${Brand.webOrigin}/organizers/club%20with%20spaces/',
      );
    });

    test('rejects missing route parameter values', () {
      expect(() => AppDeepLinks.organizer(''), throwsArgumentError);
      expect(() => AppDeepLinks.event(eventId: ''), throwsArgumentError);
    });

    test('builds consumer in-app event paths by default', () {
      expect(
        AppDeepLinks.inAppEventPath(organizerId: 'club-1', eventId: 'event-1'),
        '/organizers/club-1/events/event-1',
      );
    });

    test('builds host in-app event paths for host app role', () {
      AppConfig.configureEntrypointRole(AppRole.host);

      expect(
        AppDeepLinks.inAppEventPath(organizerId: 'club-1', eventId: 'event-1'),
        '/host/organizers/club-1/events/event-1',
      );
    });
  });
}
