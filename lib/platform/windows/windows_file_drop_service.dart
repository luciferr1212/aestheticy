import 'dart:async';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/widgets.dart';

import '../file_drop_service.dart';

/// Windows implementation of [FileDropService] backed by `desktop_drop`.
class WindowsFileDropService implements FileDropService {
  final StreamController<List<String>> _droppedController =
      StreamController<List<String>>.broadcast();
  final StreamController<FileDropHoverEvent> _hoverController =
      StreamController<FileDropHoverEvent>.broadcast();

  bool _enabled = true;
  bool _isHovering = false;
  bool _disposed = false;

  @override
  Stream<List<String>> get droppedPaths => _droppedController.stream;

  @override
  Stream<FileDropHoverEvent> get hoverEvents => _hoverController.stream;

  @override
  Future<void> initialize() async {}

  @override
  void setEnabled(bool enabled) {
    if (_disposed || _enabled == enabled) return;
    _enabled = enabled;
    if (!enabled && _isHovering) {
      _isHovering = false;
      if (!_hoverController.isClosed) {
        _hoverController.add(FileDropHoverEvent.exited);
      }
    }
  }

  void _emitHover(FileDropHoverEvent event) {
    if (_disposed || !_enabled || _hoverController.isClosed) return;
    if (event == FileDropHoverEvent.entered) {
      if (!_isHovering) {
        _isHovering = true;
        _hoverController.add(FileDropHoverEvent.entered);
      }
    } else {
      if (_isHovering) {
        _isHovering = false;
        _hoverController.add(FileDropHoverEvent.exited);
      }
    }
  }

  @override
  Widget wrapTarget({required Widget child, bool enabled = true}) {
    return DropTarget(
      enable: _enabled && enabled && !_disposed,
      onDragEntered: (_) => _emitHover(FileDropHoverEvent.entered),
      onDragExited: (_) => _emitHover(FileDropHoverEvent.exited),
      onDragDone: (details) {
        _emitHover(FileDropHoverEvent.exited);
        if (_disposed || !_enabled || _droppedController.isClosed) return;
        final paths = details.files
            .map((item) => item.path)
            .where((path) => path.isNotEmpty)
            .toList(growable: false);
        _droppedController.add(paths);
      },
      child: child,
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _isHovering = false;
    await _droppedController.close();
    await _hoverController.close();
  }
}
