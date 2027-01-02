import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The ticket screen's shape while the booked event loads: a title, the
/// ticket and the action under it. Without an event it says so instead.
class PaymentConfirmationLoadingScreen extends StatelessWidget {
  const PaymentConfirmationLoadingScreen({
    super.key,
    this.data = const CatchData.loading(),
  });

  final CatchData<void> data;

  @override
  Widget build(BuildContext context) => CatchRoot(
    child: CatchScreen(
      topBar: const CatchTopBar(
        variant: CatchTopBarVariant.moment,
        back: CatchTopBarBack(close: true),
      ),
      body: CatchDataBody<void>(
        data: data,
        sample: null,
        lane: CatchPageBodySize.reading,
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
