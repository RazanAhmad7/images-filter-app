import 'dart:async';

import 'package:photofilters/photofilters.dart';

class FilterPreloader {
  FilterPreloader._();

  static final FilterPreloader _instance = FilterPreloader._();
  static FilterPreloader get instance => _instance;

  Completer<void>? _loadingCompleter;
  bool _isReady = false;

  bool get isReady => _isReady;

  /// Warm up the filter list and any heavy initialization.
  /// Multiple callers will share the same in-flight future.
  Future<void> warmUp() {
    if (_isReady) return Future.value();
    if (_loadingCompleter != null) return _loadingCompleter!.future;

    _loadingCompleter = Completer<void>();

    // Run in next microtask to avoid blocking call site.
    scheduleMicrotask(() async {
      try {
        // Access presetFiltersList once to ensure any lazy initialization happens.
        // Some filters lazily load LUTs or compute matrices on first use.
        for (final f in presetFiltersList) {
          // No-op access to trigger any lazy computation.
          // ignore: unused_local_variable
          final name = f.name;
        }
        _isReady = true;
        _loadingCompleter?.complete();
      } catch (e, s) {
        _loadingCompleter?.completeError(e, s);
        _loadingCompleter = null;
      }
    });

    return _loadingCompleter!.future;
  }
}
