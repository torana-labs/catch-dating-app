import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A new group message while its number, messages and groups are read: the
/// boxes of the form that follows.
class HostCampaignLoadingSection extends StatelessWidget {
  const HostCampaignLoadingSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSkeleton.content(
      child: CatchStack(
        children: [
          for (final label in [
            l10n.hostsHostAudienceCampaignName,
            l10n.hostsHostAudienceMessageType,
            l10n.hostSavedAudienceFieldLabel,
          ])
            CatchPickerField(
              label: label,
              text: CatchSkeleton.sampleRecordTitle,
              onOpen: () {},
            ),
          CatchIndexRow(
            title: l10n.hostSendsDeliveryTime,
            subtitle: l10n.hostSendsSendNow,
            onTap: null,
            end: const CatchRowEnd.none(),
          ),
        ],
      ),
    );
  }
}
