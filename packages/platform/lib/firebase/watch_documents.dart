import 'dart:async';

import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/permission_fallback.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Realtime reads of the documents named by [ids], one listener each.
///
/// Never ask for a list by id (`FieldPath.documentId, whereIn:`) instead.
/// Firestore checks such a query against every document it names, so one that
/// is missing or hidden refuses the whole list. Read one by one, that
/// document is just left out.
///
/// The result is in ID order, skips documents that are missing, that the rules
/// refuse or that [read] leaves out, and waits until every document has
/// answered before publishing. Only when every one is refused is that an error.
Stream<List<T>> watchDocumentsOneByOne<S, T extends Object>({
  required List<String> ids,
  required CollectionReference<S> collection,
  required T? Function(DocumentSnapshot<S> document) read,
  required BackendErrorContext context,
  List<T> Function(List<T> values)? transform,
}) {
  final uniqueIds = ids.toSet().toList()..sort();
  if (uniqueIds.isEmpty) return Stream.value(const []);

  var subscriptions = <StreamSubscription<DocumentSnapshot<S>>>[];
  var closed = false;
  late final StreamController<List<T>> controller;
  final valuesById = <String, T?>{};
  final refused = <String>{};

  void emit() {
    if (valuesById.length < uniqueIds.length || controller.isClosed) return;
    final ordered = <T>[for (final id in uniqueIds) ?valuesById[id]];
    controller.add(
      List.unmodifiable(transform == null ? ordered : transform(ordered)),
    );
  }

  controller = StreamController<List<T>>(
    onListen: () {
      for (final id in uniqueIds) {
        subscriptions.add(
          collection
              .doc(id)
              .snapshots()
              .listen(
                (snapshot) {
                  if (closed) return;
                  refused.remove(id);
                  valuesById[id] = snapshot.exists ? read(snapshot) : null;
                  emit();
                },
                onError: (Object error, StackTrace stackTrace) {
                  if (closed) return;
                  if (isPermissionDenied(error)) {
                    refused.add(id);
                    if (refused.length < uniqueIds.length) {
                      valuesById[id] = null;
                      emit();
                      return;
                    }
                  }
                  controller.addError(error, stackTrace);
                },
              ),
        );
      }
    },
    onCancel: () async {
      closed = true;
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
      subscriptions = [];
      if (!controller.isClosed) await controller.close();
    },
  );

  return withBackendErrorStream(() => controller.stream, context: context);
}
