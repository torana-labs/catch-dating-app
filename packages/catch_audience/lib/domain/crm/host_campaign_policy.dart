import 'package:catch_audience/domain/crm/host_messaging_setup.dart';

abstract final class HostCampaignBlockers {
  static const providerSetupRequired = 'providerSetupRequired';
  static const senderInactive = 'senderInactive';
  static const templateMissing = 'templateMissing';
  static const templateUnapproved = 'templateUnapproved';
  static const noReachableRecipients = 'noReachableRecipients';
  static const audienceCoveragePartial = 'audienceCoveragePartial';
  static const audienceTooLarge = 'audienceTooLarge';
  static const eventMissing = 'eventMissing';
  static const eventUnavailable = 'eventUnavailable';
  static const formUnavailable = 'formUnavailable';
  static const scheduleInPast = 'scheduleInPast';
}

bool hostCampaignTemplateUsesInvite(HostWhatsappTemplate template) =>
    template.variableNames.any(hostCampaignIsInviteVariable);

bool hostCampaignIsInviteVariable(String name) =>
    name == 'invite_url' || name == 'invite_token';

bool hostCampaignTemplateUsesForm(HostWhatsappTemplate template) =>
    template.variableNames.any(hostCampaignIsFormVariable);

bool hostCampaignIsFormVariable(String name) =>
    name == 'form_url' || name == 'form_token';

/// A value the server fills in, so the host is never asked to type it.
bool hostCampaignIsLinkVariable(String name) =>
    hostCampaignIsInviteVariable(name) || hostCampaignIsFormVariable(name);
