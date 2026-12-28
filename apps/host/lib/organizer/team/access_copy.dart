import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';

/// The words of the team access screens.
///
/// Temporary: they move into `packages/l10n/lib/app_en.arb` under these same
/// names once another open change is done with that file. The generated
/// getters then win over these, and this file goes.
extension OrganizerAccessCopy on AppLocalizations {
  String get hostOrganizerTeamAloneNote =>
      'Invite someone and choose what they can do. Everything starts off.';
  String get hostOrganizerTeamOwnerNote =>
      'Tap someone to change what they can do. Door staff for one event are '
      'added on that event.';
  String hostOrganizerTeamHostNote({required String owner}) =>
      'Only $owner can invite people or change what they can do.';
  String get hostOrganizerTeamGone => 'They’re not on your team any more';
  String get hostOrganizerTeamOwnerOnly => 'Only the owner can change this';
  String hostOrganizerTeamOwnerOnlyBody({required String owner}) =>
      'Ask $owner if you need to do more.';

  String get hostOrganizerAccessNothing => 'Nothing turned on';
  String get hostOrganizerAccessEverything => 'Everything a host can do';
  String get hostOrganizerAccessRunsEvents => 'Runs events';
  String get hostOrganizerAccessRunsDoor => 'Runs the door';
  String hostOrganizerAccessCount({required int count, required int total}) =>
      '$count of $total turned on';

  String hostOrganizerAccessTitle({required String name}) =>
      'What $name can do';
  String get hostOrganizerAccessPicks => 'Quick picks';
  String get hostOrganizerAccessPickDoor => 'Door';
  String get hostOrganizerAccessPickEvents => 'Events';
  String get hostOrganizerAccessPickEverything => 'Everything';
  String get hostOrganizerAccessEventsGroup => 'Events and page';
  String get hostOrganizerAccessGuestsGroup => 'Guests';
  String get hostOrganizerAccessMoneyGroup => 'Money';
  String hostOrganizerAccessName(OrganizerPermission permission) =>
      switch (permission) {
        OrganizerPermission.events => 'Create and edit events',
        OrganizerPermission.door => 'Run the door and live screens',
        OrganizerPermission.page => 'Edit your page',
        OrganizerPermission.guests => 'See guests and their answers',
        OrganizerPermission.contacts => 'See phone numbers and emails',
        OrganizerPermission.messages => 'Message guests',
        OrganizerPermission.sales => 'See sales',
        OrganizerPermission.money => 'Change how you get paid',
      };
  String hostOrganizerAccessDetail(OrganizerPermission permission) =>
      switch (permission) {
        OrganizerPermission.events => 'Dates, places, tickets and forms',
        OrganizerPermission.door => 'Sees the names on the guest list',
        OrganizerPermission.page => 'Logo, photos, words and links',
        OrganizerPermission.guests => 'Profiles, history and form answers',
        OrganizerPermission.contacts => 'Also lets them export contacts',
        OrganizerPermission.messages => 'Replies, updates and WhatsApp',
        OrganizerPermission.sales => 'Ticket sales, payments and refunds',
        OrganizerPermission.money =>
          'Payment link, UPI ID, prices and memberships',
      };
  String get hostOrganizerAccessOwnerOnly =>
      'Only you can invite people, change this, hand over ownership, make '
      'refunds, pay your ${Brand.name} bill, or disconnect Razorpay and WhatsApp.';
  String hostOrganizerAccessCheckTitle({required String name}) =>
      'Check what $name can do';
  String get hostOrganizerAccessCheckBody =>
      'Hosts used to share one set of rights. We turned off money and contact '
      'details for everyone but you.';
  String get hostOrganizerAccessSave => 'Save';
  String hostOrganizerAccessSaved({required String name}) =>
      'Saved what $name can do';
  String get hostOrganizerAccessFailed =>
      'That didn’t save. Nothing has changed, so you can try again.';
  String hostOrganizerAccessMoneyTitle({required String name}) =>
      'Let $name change how you get paid?';
  String get hostOrganizerAccessMoneyBody =>
      'They can change the payment link and UPI ID your guests pay to.';
  String get hostOrganizerAccessMoneyConfirm => 'Allow';
  String get hostOrganizerAccessLeaveTitle => 'Leave without saving?';
  String get hostOrganizerAccessLeaveBody => 'Your changes won’t apply.';
  String get hostOrganizerAccessLeave => 'Leave';
  String get hostOrganizerAccessStay => 'Keep editing';
  String get hostOrganizerAccessMakeOwnerDetail => 'You stay on as a host';
  String get hostOrganizerAccessRemove => 'Remove from team';
  String get hostOrganizerAccessRemoveDetail => 'They lose access right away';

  String get hostOrganizerInviteOffNote =>
      'Choose what they can do. With nothing on, they only see your page and '
      'team.';
  String get hostOrganizerInviteOnNote =>
      'They can do this right away. You can change it any time.';
  String get hostOrganizerInviteAdd => 'Add to team';
  String get hostOrganizerInviteThem => 'them';
  String get hostOrganizerInviteNotFound =>
      'No ${Brand.name} profile uses that number. Ask them to sign up in the '
      '${Brand.name} app first, then add them here.';
  String get hostOrganizerInviteAlready =>
      'They’re already on your team. Tap them in Team to change what they can '
      'do.';
  String get hostOrganizerInviteFailed =>
      'That didn’t go through. Check the number and try again.';

  String get hostOrganizerAgentLimitGroup => 'AI agents';
  String hostOrganizerAgentLimitTitle({required String name}) =>
      '$name’s agents';
  String hostOrganizerAgentLimitSame({required String name}) => 'Same as $name';
  String get hostOrganizerAgentLimitLimited => 'Limited';
  String get hostOrganizerAgentLimitOff => 'Off';
  String hostOrganizerAgentLimitSameDetail({required String name}) =>
      'Includes what you turn on for $name later';
  String hostOrganizerAgentLimitLimitedDetail({required String name}) =>
      'You choose from what $name can do';
  String get hostOrganizerAgentLimitOffDetail =>
      'They can’t see or do anything';
  String get hostOrganizerAgentLimitNote =>
      'Agents can’t publish events, edit your page or send messages on their '
      'own.';
  String hostOrganizerAgentLimitOffNote({required String name}) =>
      'They stop as soon as you save, and messages waiting for $name’s '
      'approval can’t be sent.';
  String get hostOrganizerAgentLimitEmptyNote =>
      'With nothing turned on, this is the same as Off.';
  String hostOrganizerAgentLimitNothingNote({required String name}) =>
      'Nothing is turned on for $name yet, so an agent can’t do anything '
      'either.';
  String get hostOrganizerAgentLimitEventsGroup => 'Events';
  String hostOrganizerAgentLimitDetail(
    OrganizerPermission permission, {
    required String name,
  }) => switch (permission) {
    OrganizerPermission.events => 'Drafts only. $name publishes them',
    OrganizerPermission.door => 'Only sees who booked and who came',
    OrganizerPermission.contacts => 'Can also download them',
    OrganizerPermission.messages => 'Writes them. $name approves each one',
    OrganizerPermission.sales => 'Ticket sales, refunds and fees',
    OrganizerPermission.money => 'Only sets prices on draft events',
    _ => hostOrganizerAccessDetail(permission),
  };
  String hostOrganizerAgentLimitSaved({required String name}) =>
      'Saved what $name’s agents can do';
  String hostOrganizerAgentLimitConnected({required String name}) =>
      'Connected by $name';
  String hostOrganizerAgentLimitNone({required String name}) =>
      '$name hasn’t connected an agent. This applies as soon as they do.';
  String hostOrganizerAgentLimitListFailed({required String name}) =>
      '$name’s connected agents didn’t load';
  String get hostOrganizerAgentLimitListFailedBody =>
      'You can still change what they can do.';

  String hostOrganizerAgentsLimitedTitle({required String owner}) =>
      '$owner limits your agents';
  String get hostOrganizerAgentsLimitedBody =>
      'They can do less than you can. Each one shows what it can do.';
  String hostOrganizerAgentsOffTitle({required String owner}) =>
      '$owner turned off your agents';
  String get hostOrganizerAgentsOffBody =>
      'They stay connected, but can’t see or do anything for now.';
  String get hostOrganizerAgentsOffEmptyTitle => 'Agents are off for you';
  String hostOrganizerAgentsOffEmptyBody({required String owner}) =>
      'Ask $owner if you want to connect one.';
  String get hostOrganizerAgentsOffFact => 'Off';
  String hostOrganizerAgentsOffFactOwner({required String name}) =>
      'Off. You turned off $name’s agents';
  String get hostOrganizerAgentsChangeAccess => 'Change access';
  String hostOrganizerAgentsChangeAccessLabel({required String agent}) =>
      'Change what $agent can do';
}
