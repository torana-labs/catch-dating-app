import 'package:catch_platform/persistence/command_journal_storage.dart';
import 'package:catch_platform/persistence/command_journal_storage_indexed_db.dart';
import 'package:idb_shim/idb_browser.dart';

Future<CommandJournalStorage> openOnDeviceStorage() =>
    // copy:allow-inline(Stable IndexedDB database identifier, not visible copy)
    IndexedDbCommandJournalStorage.open(
      idbFactoryNative,
      name: 'catch_kept_v1',
    );
