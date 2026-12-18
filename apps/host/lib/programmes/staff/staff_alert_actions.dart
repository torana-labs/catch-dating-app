import 'dart:math';

final _random = Random.secure();

/// A fresh `resolveProgramAlert` request id for one tap.
String staffAlertRequestId() =>
    'alert-${DateTime.now().microsecondsSinceEpoch}-${_random.nextInt(1 << 30)}';
