import 'dart:io';

import 'package:catch_platform/persistence/command_journal_storage.dart';
import 'package:catch_platform/persistence/command_journal_storage_sqlite.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

/// The folder phones leave out of their backups. The Host app's Android
/// backup rules name it, and iOS is told each time it is opened.
const onDeviceStorageFolder = 'on_this_device';

const _channel = MethodChannel('catch/on_device_storage');

Future<CommandJournalStorage> openOnDeviceStorage() async {
  final support = await getApplicationSupportDirectory();
  final directory = Directory('${support.path}/$onDeviceStorageFolder');
  await directory.create(recursive: true);
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    await _channel.invokeMethod<void>('leaveOutOfBackups', directory.path);
  }
  final database = sqlite3.open('${directory.path}/kept_v1.sqlite')
    // Overwrite what is dropped, so it does not linger in the file.
    ..execute('PRAGMA secure_delete = ON');
  return SqliteCommandJournalStorage(database);
}
