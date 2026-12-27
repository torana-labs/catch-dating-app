// copy:allow-file(Final wording waiting to move into app_en.arb under the same names)
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';

/// The wording of the WhatsApp and Payments connections until it moves into
/// app_en.arb. Each name is the message's key, so once the keys are generated
/// they win over these and this file can go with no other change.
extension HostConnectionCopy on AppLocalizations {
  String get hostWhatsappTitle => 'WhatsApp';
  String get hostWhatsappRowNote => 'Send from your own number';

  String get hostWhatsappFromOutmore => 'Messages come from ${Brand.name}';
  String get hostWhatsappFromYou => 'Messages come from you';

  String get hostWhatsappNotConnectedBody =>
      'We send your messages with your name in them, and choose the best way '
      'to reach each guest.';
  String get hostWhatsappConnectBody =>
      'Connect your own WhatsApp Business number and WhatsApp messages come '
      'from you. We add our message wording to your account for Meta to '
      'approve, and Meta bills you for messages directly.';
  String get hostWhatsappConnectBrowserBody =>
      'Connecting opens your browser. Come back here when you’re done.';
  String get hostWhatsappConnectAppNumberBody =>
      'You can use a number that’s already in the WhatsApp Business app. '
      'Broadcast lists stop working there, and linked devices need linking '
      'again.';
  String get hostWhatsappUnavailableBody =>
      'You can’t connect your own number right now. We keep sending your '
      'messages.';
  String get hostWhatsappConnect => 'Connect WhatsApp';

  String get hostWhatsappOneStepLeft => 'One step left';
  String get hostWhatsappCardBody =>
      'Meta needs a payment card on your WhatsApp account before it sends '
      'messages. Add one, then send yourself a test.';
  String get hostWhatsappAddCard => 'Add a card at Meta';
  String get hostWhatsappCardAdded => 'I’ve added it';
  String get hostWhatsappTestNeedsCard =>
      'Your test didn’t arrive because Meta still needs a payment card.';
  String get hostWhatsappTestFailed =>
      'Your test didn’t arrive. Check the number, then send it again.';

  String get hostWhatsappApprovalWaiting => 'Waiting for Meta';
  String get hostWhatsappApprovalWaitingBody =>
      'Meta is checking the message wording we added to your account. This '
      'can take up to a day. You can add a payment card while you wait.';

  String get hostWhatsappMessageNeededBody =>
      'Meta has to approve a message before your number can send it. Create '
      'one in WhatsApp Manager, then check again here.';
  String get hostWhatsappOpenManager => 'Open WhatsApp Manager';

  String get hostWhatsappChecking => 'Checking';
  String get hostWhatsappConnectingBody =>
      'Finish connecting in the Meta window.';
  String get hostWhatsappCheckingBody =>
      'We sent a test to your phone. This page updates when it arrives.';
  String get hostWhatsappSendAgain => 'Send it again';

  String get hostWhatsappMetaBillsBody =>
      'Meta bills you directly for these messages.';
  String get hostWhatsappSendTest => 'Send yourself a test';
  String get hostWhatsappTestSent => 'Test sent. Check your phone.';

  String get hostWhatsappReconnectBody =>
      'WhatsApp removed our access to your number. No WhatsApp messages go '
      'out from it until you reconnect.';
  String get hostWhatsappReconnect => 'Reconnect WhatsApp';

  String get hostWhatsappDisconnectTitle => 'Disconnect your WhatsApp number?';
  String get hostWhatsappDisconnectBody =>
      'WhatsApp messages stop coming from your number, and guests’ replies to '
      'it no longer reach ${Brand.name}. You can connect it again later.';

  String get hostWhatsappTestSheetBody =>
      'We’ll send one WhatsApp message to check that your number works.';
  String get hostWhatsappTestPhone => 'Your phone number';
  String get hostWhatsappTestPhoneHelp =>
      'Include the country code. Don’t use the number you connected.';
  String get hostWhatsappTestSubmit => 'Send test';

  String get hostWhatsappCountsTitle => 'Last 30 days';
  String get hostWhatsappCountsNote => 'From your number';
  String get hostWhatsappSent => 'Sent';
  String get hostWhatsappDelivered => 'Delivered';
  String get hostWhatsappRead => 'Read';

  String get hostPaymentsInTitle => 'Guests pay you';
  String get hostPaymentsTransferNote =>
      'Guests pay you straight from their banking or wallet app';
  String hostPaymentsNoProviderAccount({
    required String providerLabel,
    required String providerWebsite,
  }) =>
      'No $providerLabel account yet? Create one at $providerWebsite and '
      'finish $providerLabel’s verification, then connect it here.';
  String get hostPaymentsLinkNote => 'A payment page you already use';
  String get hostPaymentQrTitle => 'Add your payment QR';
  String get hostPaymentQrEmpty =>
      'Guests scan it to pay you. Use the one from your bank or wallet.';
  String get hostPaymentQrSheetBody =>
      'Point your camera at the QR from your bank or wallet, or choose a '
      'picture of it.';
  String get hostPaymentQrCameraBody =>
      'Point your camera at the QR from your bank or wallet.';
  String get hostPaymentQrChoose => 'Choose a picture';
  String get hostPaymentQrNotFound =>
      'There’s no QR in that picture. Try a clearer one.';
  String get hostPaymentQrWrong =>
      'That isn’t a payment QR. Use the one guests scan to pay you.';
  String get hostPaymentQrUnreadable =>
      'We couldn’t read that picture. Try again, or use the camera.';
  String hostPaymentQrPays({required String name}) => 'Pays $name';
  String get hostPaymentQrOwnerUnnamed => 'the account in this QR';
  String get hostPaymentQrAdded => 'Added';
  String get hostPaymentQrRemove => 'Remove payment QR';
  String get hostPaymentQrRemoveBody => 'Guests stop seeing it.';
  String get hostSalesEntryNone => 'No sales yet';
  String get hostOrganizerBillNoneNote =>
      '${Brand.name} bills you when a billing cycle ends, for sales after your '
      'free trial and any WhatsApp messages we send for you.';
  String get hostPaymentsOutTitle => 'What you pay ${Brand.name}';
}
