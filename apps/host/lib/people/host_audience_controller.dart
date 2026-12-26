import 'package:catch_audience/data/crm/host_campaign_repository.dart';
import 'package:catch_audience/data/crm/host_communication_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/audience_tags.dart';
import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_audience_controller.g.dart';

@riverpod
HostAudienceController hostAudienceController(Ref ref) =>
    HostAudienceController(
      ref.watch(hostCommunicationRepositoryProvider),
      ref.watch(hostWhatsappRepositoryProvider),
      ref.watch(hostCampaignRepositoryProvider),
      ref.watch(cacheTagsProvider),
    );

class HostAudienceController {
  const HostAudienceController(
    this._communication,
    this._whatsapp,
    this._campaign,
    this._tags,
  );

  static final prepareManualSendMutation = Mutation<HostManualSendTask>();

  final HostCommunicationRepository _communication;
  final HostWhatsappRepository _whatsapp;
  final HostCampaignRepository _campaign;
  final CacheTagRegistry _tags;

  /// Every WhatsApp setup command changes the organizer's messaging setup.
  Future<T> _changingMessagingSetup<T>(
    String organizerId,
    Future<T> Function() command,
  ) async {
    final result = await command();
    _tags.invalidate({AudienceTags.messagingSetup(organizerId)});
    return result;
  }

  Future<HostMessagingSetup> completeWhatsappConnection({
    required String organizerId,
    required HostWhatsappSignupResult result,
  }) => _changingMessagingSetup(
    organizerId,
    () => _whatsapp.completeWhatsappConnection(organizerId, result),
  );

  Future<HostMessagingSetup> syncWhatsappTemplates({
    required String organizerId,
    required String connectionId,
  }) => _changingMessagingSetup(
    organizerId,
    () => _whatsapp.syncWhatsappTemplates(organizerId, connectionId),
  );

  Future<HostMessagingSetup> disconnectWhatsapp({
    required String organizerId,
    required String connectionId,
  }) => _changingMessagingSetup(
    organizerId,
    () => _whatsapp.disconnectWhatsapp(organizerId, connectionId),
  );

  Future<HostMessagingSetup> sendWhatsappTest({
    required String organizerId,
    required String connectionId,
    required String templateId,
    required String toE164,
    required Map<String, String> templateVariables,
  }) => _changingMessagingSetup(
    organizerId,
    () => _whatsapp.sendWhatsappTest(
      organizerId: organizerId,
      connectionId: connectionId,
      templateId: templateId,
      toE164: toE164,
      templateVariables: templateVariables,
    ),
  );

  Future<HostCampaign> saveAndPreviewCampaign({
    required String organizerId,
    required HostCampaignDraft draft,
  }) async {
    final saved = await _campaign.upsertCampaign(organizerId, draft);
    return _campaign.previewCampaign(organizerId, saved);
  }

  Future<HostCampaign> approveCampaign({
    required String organizerId,
    required HostCampaign campaign,
  }) => _campaign.approveCampaign(organizerId, campaign);

  Future<HostCampaign> dispatchCampaign({
    required String organizerId,
    required HostCampaign campaign,
  }) => _campaign.dispatchCampaign(organizerId, campaign);

  Future<HostCampaign> cancelCampaign({
    required String organizerId,
    required HostCampaign campaign,
  }) => _campaign.cancelCampaign(organizerId, campaign);

  Future<HostCampaign> getCampaignReport({
    required String organizerId,
    required String campaignId,
  }) => _campaign.getCampaignReport(organizerId, campaignId);

  Future<HostManualSendTask> prepareManualSendTask({
    required String organizerId,
    required String contactId,
    required String requestId,
    required String prefillText,
  }) => _communication.prepareManualSendTask(
    organizerId: organizerId,
    contactId: contactId,
    requestId: requestId,
    prefillText: prefillText,
  );

  Future<HostManualSendTask> recordManualHandoffOpened(
    HostManualSendTask task,
  ) => _communication.recordManualHandoffOpened(task);

  Future<HostManualSendTask> validateManualSendTaskLaunch(
    HostManualSendTask task,
  ) => _communication.validateManualSendTaskLaunch(task);

  Future<HostManualSendTask> markManualSendTask(
    HostManualSendTask task,
    HostManualSendTaskAction action,
  ) => _communication.markManualSendTask(task, action);

  Future<HostManualSendTaskReplan> replanManualSendTasks({
    required String organizerId,
    required List<String> taskIds,
  }) => _communication.replanManualSendTasks(
    organizerId: organizerId,
    taskIds: taskIds,
  );
}
