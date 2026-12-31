import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/persistence/on_device_storage_provider.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/misc.dart';

/// A signed-in phone that keeps form drafts in [phone], so a page opened
/// again with the same one finds what was typed.
List<Override> keptDraftOverrides(MemoryCommandJournalStorage phone) => [
  firebaseAuthProvider.overrideWithValue(
    MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'host-1')),
  ),
  onDeviceStorageProvider.overrideWithValue(() async => phone),
];
