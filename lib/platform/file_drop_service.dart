import 'dart:async';

import 'package:flutter/widgets.dart';

/// Hover state events emitted by [FileDropService] during an OS drag operation.
enum FileDropHoverEvent {
  /// A drag session entered the target window.
  entered,

  /// A drag session exited the target window or completed.
  exited,
}

/// Abstract OS drag-and-drop service for receiving dropped file/folder paths.
abstract class FileDropService {
  /// Broadcast stream of raw path batches dropped onto the main window.
  Stream<List<String>> get droppedPaths;

  /// Broadcast stream of drag enter/exit hover events.
  Stream<FileDropHoverEvent> get hoverEvents;

  /// Initializes platform listeners for drag-and-drop events.
  Future<void> initialize();

  /// Enables or disables forwarding of drop/hover events (disabled in mini mode).
  void setEnabled(bool enabled);

  /// Wraps [child] with the platform drop target when supported.
  Widget wrapTarget({required Widget child, bool enabled = true});

  /// Releases platform listeners and closes streams.
  Future<void> dispose();
}
