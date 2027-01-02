import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The ticket screen's shape while the booked event loads: a title, the
/// ticket and the action under it.
class PaymentConfirmationLoadingScreen extends StatelessWidget {
  const PaymentConfirmationLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) => CatchRoot(
    child: CatchScreen(
      topBar: const CatchTopBar(
        variant: CatchTopBarVariant.moment,
        back: CatchTopBarBack(close: true),
      ),
      body: CatchDataBody<void>(
        data: const CatchData.loading(),
        sample: null,
        sectionsBuilder: (_) => const [
          CatchText(
            CatchSkeleton.samplePersonName,
            variant: CatchTextVariant.pageTitle,
          ),
          CatchTicket(
            title: CatchSkeleton.sampleRecordTitle,
            format: CatchFormat.games,
            facts: [
              CatchTicketFact(
                label: CatchSkeleton.sampleDateText,
                value: CatchSkeleton.sampleTimestampText,
              ),
              CatchTicketFact(
                label: CatchSkeleton.sampleDateText,
                value: CatchSkeleton.sampleLocationText,
              ),
            ],
          ),
          CatchButton(
            label: CatchSkeleton.sampleRecordTitle,
            fullWidth: true,
            onPressed: null,
          ),
        ],
      ),
    ),
  );
}
