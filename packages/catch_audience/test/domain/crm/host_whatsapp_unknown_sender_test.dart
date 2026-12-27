import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_whatsapp_thread.dart';
import 'package:catch_kernel/read_model_family.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/firebase/scoped_read_models.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

/// Any call to the server fails with an UnimplementedError.
class _Functions extends Fake implements FirebaseFunctions {}

void main() {
  final firestore = FakeFirebaseFirestore();
  final whatsapp = HostWhatsappRepository(
    _Functions(),
    firestore: firestore,
    summaries: ScopedReadModelReader(
      firestore,
      family: hostReadModels,
      actorId: () => 'host-1',
    ),
    clock: AppClock.custom(() => DateTime(2026, 12, 27, 11)),
  );

  Future<Object?> replyTo(HostWhatsappThreadDetail thread) async {
    try {
      await whatsapp.sendWhatsappReply(
        organizerId: 'organizer-1',
        thread: thread,
        body: 'Yes, it is.',
        idempotencyKey: 'reply-1',
      );
      return null;
    } on Object catch (error) {
      return error;
    }
  }

  HostWhatsappThreadDetail thread(String contactId) => HostWhatsappThreadDetail(
    organizerId: 'organizer-1',
    threadId: 'thread-1',
    contactId: contactId,
    displayName: 'Unknown number',
    lastInboundAt: DateTime(2026, 12, 27, 10),
    serviceWindowExpiresAt: DateTime(2026, 12, 28, 10),
    serviceWindowOpen: true,
    messages: const [],
    messagesTruncated: false,
  );

  test('only the stand-in for a contact counts as an unknown number', () {
    expect(thread('unknown_${'a' * 40}').isUnknownSender, isTrue);
    expect(thread('contact-1').isUnknownSender, isFalse);
  });

  test(
    'a reply to an unknown number says to answer them in WhatsApp',
    () async {
      final error = await replyTo(thread('unknown_${'a' * 40}'));
      expect(
        appErrorMessage(
          error!,
          l10n: AppLocalizationsEn(),
          context: AppErrorContext.chat,
        ),
        'We can’t reply to this number yet. Answer them in WhatsApp.',
      );
      // A contact's reply still goes to the server.
      expect(
        await replyTo(thread('contact-1')),
        isNot(same(hostWhatsappUnknownNumber)),
      );
    },
  );
}
