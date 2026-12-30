import 'dart:async';

import 'package:catch_platform/persistence/command_journal_provider.dart';
import 'package:catch_platform/persistence/command_journal_storage.dart';
import 'package:catch_platform/persistence/on_device_storage_native.dart'
    if (dart.library.js_interop) 'package:catch_platform/persistence/on_device_storage_web.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'on_device_storage_provider.g.dart';

// keepalive: account-free: one database connection per Host app process; what
// is kept in it names its account inside.
/// Opens the storage for what must stay on this device, apart from the
/// command journal because phones leave this one out of their backups. When
/// that cannot be arranged it does not open.
@Riverpod(keepAlive: true)
CommandJournalStorageOpener onDeviceStorage(Ref ref) {
  Future<CommandJournalStorage>? opening;
  ref.onDispose(() {
    if (opening case final database?) {
      unawaited(database.then((db) => db.close()).onError<Object>((_, _) {}));
    }
  });
  return () =>
      opening ??= openOnDeviceStorage().onError<Object>((error, stack) {
        opening = null;
        Error.throwWithStackTrace(error, stack);
      });
}
