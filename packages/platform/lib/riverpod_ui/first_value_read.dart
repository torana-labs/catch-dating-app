import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

/// One read of a stream provider's first value.
///
/// `ref.read(provider.future)` does not listen, so a stream nobody else is
/// watching is disposed while it loads and the read fails with a
/// `ProviderDisposedException`. These hold a listener until the value or the
/// stream's own error arrives.
extension FirstValueRef on Ref {
  Future<T> readFirstValue<T>(ProviderListenable<Future<T>> future) {
    final held = listen(future, (_, _) {});
    return held.read().whenComplete(held.close);
  }
}

/// The same read from a widget's action or an `initState`.
extension FirstValueWidgetRef on WidgetRef {
  Future<T> readFirstValue<T>(ProviderListenable<Future<T>> future) {
    final held = listenManual(future, (_, _) {});
    return held.read().whenComplete(held.close);
  }
}

/// The same read through a container, for an action that outlives its screen.
extension FirstValueContainer on ProviderContainer {
  Future<T> readFirstValue<T>(ProviderListenable<Future<T>> future) {
    final held = listen(future, (_, _) {});
    return held.read().whenComplete(held.close);
  }
}
