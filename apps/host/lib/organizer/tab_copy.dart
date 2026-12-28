import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';

/// The words of the Organizer tab and the screens its rows open.
///
/// Temporary, like `team/access_copy.dart`: they move into
/// `packages/l10n/lib/app_en.arb` under these same names once another open
/// change is done with that file. The generated getters then win over these,
/// and this file goes.
extension OrganizerTabCopy on AppLocalizations {
  // The top bar.
  String get hostOrganizerTabPageLive => 'Page live';
  String get hostOrganizerTabPageNotLive => 'Page not live yet';
  String get hostOrganizerTabCopyLink => 'Copy page link';
  String get hostOrganizerTabLinkCopied => 'Page link copied';
  String get hostOrganizerTabLinkNotCopied =>
      'The link didn’t copy. Try again.';

  // The page that guests can't see yet.
  String get hostOrganizerTabPageStart => 'Set up your page';
  String get hostOrganizerTabPageAlmost => 'Your page is almost ready';
  String get hostOrganizerTabPageNextWords =>
      'Guests can’t see it yet. Next: add your area and a few words about you.';
  String get hostOrganizerTabPageNextPictures =>
      'Guests can’t see it yet. Next: add a logo and a photo.';
  String get hostOrganizerTabPageNextShow =>
      'Guests can’t see it yet. Next: turn it on.';
  String hostOrganizerTabPageNextOwner({required String owner}) =>
      'Guests can’t see it yet. Only $owner can turn it on.';
  String get hostOrganizerTabPageStartAction => 'Set up page';
  String get hostOrganizerTabPageFinishAction => 'Finish page';

  // Nothing turned on.
  String get hostOrganizerTabNothingTitle => 'Nothing is turned on for you yet';
  String hostOrganizerTabNothingBody({
    required String owner,
    required String organizer,
  }) => 'Ask $owner, who runs $organizer, to choose what you can do.';

  // The last thirty days.
  String get hostOrganizerTabNumbersFailedTitle => 'Your numbers didn’t load';
  String get hostOrganizerTabNumbersFailedBody =>
      'Everything else on this page still works.';
  String get hostOrganizerTabNumbersNoneTitle =>
      'Numbers start with your first event';
  String get hostOrganizerTabNumbersNoneBody =>
      'Bookings, sales and page visits will show here.';
  String get hostOrganizerTabNumbersNoneAction => 'Create an event';

  // Money.
  String get hostOrganizerTabMoneyTitle => 'Money';
  String get hostOrganizerTabPaidTitle => 'Getting paid';
  String hostOrganizerTabPaidReady({required String provider}) =>
      '$provider, and other ways guests can pay';
  String get hostOrganizerTabPaidOther => 'How guests pay you';
  String hostOrganizerTabPaidConnect({required String provider}) =>
      'Connect $provider to sell tickets';
  String hostOrganizerTabPaidConnecting({required String provider}) =>
      'Finish connecting $provider';
  String hostOrganizerTabPaidBroken({required String provider}) =>
      '$provider needs you to sign in again';
  String get hostOrganizerTabConnected => 'Connected';
  String get hostOrganizerTabNotSetUp => 'Not set up';
  String get hostOrganizerTabFix => 'Fix';
  String get hostOrganizerTabToDo => 'To do';
  String get hostOrganizerTabSalesNote => 'Payments and refunds';
  String get hostOrganizerTabSalesNone => 'Nothing sold yet';
  String hostOrganizerTabSalesRefunds({required int count}) =>
      count == 1 ? '1 refund to make' : '$count refunds to make';
  String get hostOrganizerTabMembershipsNone => 'Sell monthly or yearly passes';
  String hostOrganizerTabMembers({required int count}) =>
      count == 1 ? '1 member' : '$count members';
  String hostOrganizerTabPlans({required int count}) =>
      count == 1 ? '1 plan' : '$count plans';
  String get hostOrganizerTabNone => 'None';
  String get hostOrganizerTabBillTitle => '${Brand.name} plan and bill';
  String get hostOrganizerTabBillNote => 'Your plan, and each bill so far';
  String hostOrganizerTabBillDue({
    required String period,
    required String date,
  }) => '$period bill, due $date';
  String get hostOrganizerTabTrialNotStarted =>
      'Your free trial starts with your first event';

  // Team and tools.
  String get hostOrganizerTabTeamTitle => 'Team and tools';
  String get hostOrganizerTabTeamAlone =>
      'Add people and choose what they can do';
  String get hostOrganizerTabTeamOwner => 'Choose what each person can do';
  String get hostOrganizerTabTeamHost => 'See who is on the team';
  String get hostOrganizerTabTeamJustYou => 'Just you';
  String get hostOrganizerTabWhatsappReady => 'Sends from your own number';
  String get hostOrganizerTabWhatsappNone =>
      'Message guests from your own number';
  String get hostOrganizerTabWhatsappStep => 'Finish setting up your number';
  String get hostOrganizerTabWhatsappBroken => 'Messages are not being sent';
  String get hostOrganizerTabAgentsNote => 'AI assistants that can work here';

  // You.
  String get hostOrganizerTabSettingsNote =>
      'Your profile, sign-in and account';
  String get hostOrganizerTabHelpNote => 'Guides, terms and privacy';

  // Getting paid.
  String get hostOrganizerPaidDetailsTitle => 'Your payment details';
  String hostOrganizerPaidOwnerDisconnects({required String owner}) =>
      'Only $owner can disconnect it.';

  // Event defaults.
  String get hostEventDefaultsPriceLocked => 'Needs “Change how you get paid”';

  // Plan and bill.
  String get hostOrganizerBillsTitle => 'All bills';
  String get hostOrganizerBillsFailedTitle => 'Your bills didn’t load';
  String get hostOrganizerBillsFailedBody => 'Nothing about them has changed.';
  String hostOrganizerBillTrialEnds({required String date}) =>
      'Free trial ends on $date';
  String hostOrganizerBillTrialEnded({required String date}) =>
      'Your free trial ended on $date';
  String hostOrganizerBillTrialLeft({required int days}) =>
      days == 1 ? '1 day left' : '$days days left';

  // Settings and Help.
  String get hostOrganizerSettingsProfileTitle => 'Your profile';
  String get hostOrganizerSettingsNameAndBio => 'Name and bio';
  String get hostOrganizerSettingsSeeProfile => 'See your profile';
  String get hostOrganizerSettingsSeeProfileNote => 'What guests see';
  String get hostOrganizerSettingsOrganizersTitle => 'Organizers';
  String get hostOrganizerSettingsSwitchNote => 'Or start another one';
  String get hostOrganizerHelpGuidesNote =>
      'How to run events, get paid and more';
  String get hostOrganizerHelpEmpty => 'Nothing to read here yet';
  String hostOrganizerHelpVersion({required String version}) =>
      'Version $version';

  // Your page so far.
  String get hostOrganizerJourneyEmpty => 'Nothing has happened here yet';

  // The Events tab's menu.
  String get hostEventsMenu => 'More event options';
  String get hostEventsMenuDefaults => 'Event defaults';
  String get hostEventsMenuDefaultsNote => 'What new events start with';
  String get hostEventsMenuGuide => 'Live event guide';
  String get hostEventsMenuGuideNote => 'The plan new events start with';
  String get hostEventsMenuRehearse => 'Rehearse a night';
  String get hostEventsMenuRehearseNote => 'Practice with made-up guests';

  /// What a screen says to a host who may not use it.
  String hostOrganizerLockedTitle(OrganizerPermission permission) =>
      switch (permission) {
        OrganizerPermission.events => 'You can’t change events yet',
        OrganizerPermission.door => 'You can’t run the door yet',
        OrganizerPermission.page => 'You can’t edit the page yet',
        OrganizerPermission.guests => 'You can’t see guests yet',
        OrganizerPermission.contacts => 'You can’t see contact details yet',
        OrganizerPermission.messages => 'You can’t message guests yet',
        OrganizerPermission.sales => 'You can’t see sales yet',
        OrganizerPermission.money => 'You can’t change how you get paid yet',
      };
  String hostOrganizerLockedBody({
    required String owner,
    required String permission,
  }) => 'Ask $owner to turn on “$permission” for you.';
  String get hostOrganizerLockedOwnerTitle => 'Only the owner can see this';
  String hostOrganizerLockedOwnerBody({required String owner}) =>
      'Ask $owner if you need to know more.';
}
