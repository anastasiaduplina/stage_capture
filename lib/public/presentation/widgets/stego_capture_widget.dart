import 'dart:async';

import 'package:flutter/material.dart';
import 'package:screenshot/screenshot.dart';

import '../../../internal/data/screenshot/system_screenshot_repository.dart';
import '../../../internal/domain/managers/system_screenshot_coordinator_manager.dart';
import '../../domain/controllers/stego_capture_controller.dart';
import '../../domain/models/capture_mode.dart';
import '../../domain/models/screenshot_context.dart';

/// **Widget** — wraps [child] with optional programmatic capture and OS screenshot listening.
class StegoCaptureWidget extends StatefulWidget {
  /// Controller that owns processing pipeline and capture settings.
  final StegoCaptureController controller;

  /// Application UI subtree to wrap and optionally capture.
  final Widget child;

  const StegoCaptureWidget({
    super.key,
    required this.controller,
    required this.child,
  });

  @override
  State<StegoCaptureWidget> createState() => _StegoCaptureHostState();
}

class _StegoCaptureHostState extends State<StegoCaptureWidget> {
  final _detector = SystemScreenshotRepository();
  SystemScreenshotCoordinatorManager? _coordinator;
  StreamSubscription<ScreenshotContext>? _sub;
  StegoCaptureMode? _lastSyncedMode;
  StegoCaptureController? _lastSyncedController;

  @override
  void initState() {
    super.initState();
    _coordinator = SystemScreenshotCoordinatorManager(
      onDeliver: widget.controller.handleSystemScreenshot,
    );
    _syncSystemScreenshotSubscription();
  }

  /// Resyncs listeners when controller instance or mode changes.
  @override
  void didUpdateWidget(covariant StegoCaptureWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.controller.mode != widget.controller.mode) {
      _syncSystemScreenshotSubscription();
    }
  }

  @override
  void dispose() {
    _coordinator?.dispose();
    unawaited(_sub?.cancel());
    _detector.dispose();
    super.dispose();
  }

  /// Wraps [child] into [Screenshot] when programmatic mode is enabled.
  @override
  Widget build(BuildContext context) {
    _syncSystemScreenshotSubscription();
    final c = widget.controller;
    final wrapProgrammatic = c.mode == StegoCaptureMode.programmatic ||
        c.mode == StegoCaptureMode.both;

    final surface = Theme.of(context).colorScheme.surface;
    Widget tree = Material(
      type: MaterialType.canvas,
      color: surface,
      child: widget.child,
    );
    if (wrapProgrammatic) {
      tree = Screenshot(
        controller: c.screenshotController,
        child: tree,
      );
    }
    return tree;
  }

  /// Returns whether the current mode should listen to system screenshots.
  bool _listensForSystemShots(StegoCaptureMode mode) =>
      mode == StegoCaptureMode.systemListener || mode == StegoCaptureMode.both;

  /// Keeps the screenshot stream subscription aligned with controller state.
  void _syncSystemScreenshotSubscription() {
    if (_lastSyncedController == widget.controller &&
        _lastSyncedMode == widget.controller.mode) {
      return;
    }

    final want = _listensForSystemShots(widget.controller.mode);
    unawaited(_sub?.cancel());
    _sub = null;
    if (want) {
      _sub = _detector.onScreenshot.listen((event) {
        if (widget.controller.mode == StegoCaptureMode.programmatic) {
          return;
        }
        _coordinator!.handleEvent(event);
      });
    }
    _lastSyncedController = widget.controller;
    _lastSyncedMode = widget.controller.mode;
  }
}
