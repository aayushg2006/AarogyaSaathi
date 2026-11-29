import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session.dart';

/// Created in main() and injected with ProviderScope.overrides.
final sessionGateProvider = Provider<SessionGate>(
  (ref) => throw UnimplementedError(
    'sessionGateProvider must be overridden in main()',
  ),
);
