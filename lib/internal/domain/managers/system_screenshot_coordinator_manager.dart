import 'dart:async';

import '../../../../public/domain/models/screenshot_context.dart';

typedef ScreenshotDelivery = Future<void> Function(ScreenshotContext event);

/// **Manager** — debounces, deduplicates, and suppresses self-triggered screenshot events.
class SystemScreenshotCoordinatorManager {
  final ScreenshotDelivery onDeliver;
  final Duration debounce;
  final Duration suppressWindow;
  final Duration processedIdTtl;

  DateTime? _suppressUntil;
  final Map<String, DateTime> _recentlyProcessedMediaIds = {};
  Timer? _debounceTimer;
  ScreenshotContext? _pendingEvent;
  bool _deliveryInFlight = false;

  SystemScreenshotCoordinatorManager({
    required this.onDeliver,
    this.debounce = const Duration(milliseconds: 700),
    this.suppressWindow = const Duration(seconds: 3),
    this.processedIdTtl = const Duration(minutes: 2),
  });

  /// Accepts raw system screenshot events and schedules debounced delivery.
  void handleEvent(ScreenshotContext event) {
    final now = DateTime.now();
    if (_suppressUntil != null && now.isBefore(_suppressUntil!)) {
      return;
    }

    _pruneProcessedIds();
    final mediaId = _mediaStoreIdFromPath(event.path);
    if (mediaId != null && _recentlyProcessedMediaIds.containsKey(mediaId)) {
      return;
    }
    if (_deliveryInFlight) {
      return;
    }

    _pendingEvent = event;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () {
      final now = DateTime.now();
      if (_suppressUntil != null && now.isBefore(_suppressUntil!)) {
        _pendingEvent = null;
        return;
      }
      if (_deliveryInFlight) {
        _pendingEvent = null;
        return;
      }
      final e = _pendingEvent;
      _pendingEvent = null;
      if (e != null) {
        unawaited(_deliver(e));
      }
    });
  }

  /// Delivers the effective event and updates suppression/deduplication state.
  Future<void> _deliver(ScreenshotContext event) async {
    if (_deliveryInFlight) {
      return;
    }
    _deliveryInFlight = true;
    try {
      await onDeliver(event);
      final mediaId = _mediaStoreIdFromPath(event.path);
      if (mediaId != null) {
        _recentlyProcessedMediaIds[mediaId] = DateTime.now();
      }
      _suppressUntil = DateTime.now().add(suppressWindow);
      _pendingEvent = null;
      _debounceTimer?.cancel();
    } finally {
      _deliveryInFlight = false;
    }
  }

  /// Extracts Android MediaStore numeric id from observer file path.
  String? _mediaStoreIdFromPath(String? path) {
    if (path == null || path.isEmpty) {
      return null;
    }
    final match = RegExp(r'/internal/images/media/(\d+)$').firstMatch(path);
    return match?.group(1);
  }

  /// Removes processed ids that are older than [processedIdTtl].
  void _pruneProcessedIds() {
    if (_recentlyProcessedMediaIds.isEmpty) {
      return;
    }
    final now = DateTime.now();
    _recentlyProcessedMediaIds.removeWhere(
      (_, t) => now.difference(t) > processedIdTtl,
    );
  }

  void dispose() {
    _debounceTimer?.cancel();
  }
}
