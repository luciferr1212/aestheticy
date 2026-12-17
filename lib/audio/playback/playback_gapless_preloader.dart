import 'dart:async';

import '../../diagnostics/app_logger.dart';
import '../audio_engine.dart';
import '../audio_models.dart';
import '../playback_queue.dart';

/// Internal gapless preload collaborator for [PlaybackController].
class PlaybackGaplessPreloader {
  final AudioEngine engine;
  final PlaybackQueue queue;
  final bool Function() isDisposed;
  final void Function(AudioError error) emitError;
  final bool Function()? isStopAfterArmed;
  final bool Function()? hasCurrentTrack;

  int _gen = 0;
  Future<void>? _activePreload;

  PlaybackGaplessPreloader({
    required this.engine,
    required this.queue,
    required this.isDisposed,
    required this.emitError,
    this.isStopAfterArmed,
    this.hasCurrentTrack,
  });

  /// Asks the engine to prepare the next track. Serialized latest-wins and
  /// never throws: a failure is reported as a non-fatal error and playback continues.
  Future<void> preloadNext() async {
    if (isDisposed() || !engine.capabilities.gapless) return;
    final gen = ++_gen;
    final prev = _activePreload;
    final next = prev == null
        ? _runPreload(gen)
        : prev.catchError((Object e, StackTrace st) {
            AppLogger.instance.warn(
              'PlaybackController',
              'Previous preload failed in serialization chain',
              e,
              st,
            );
          }).then((_) => _runPreload(gen));
    late final Future<void> tracked;
    tracked = next.whenComplete(() {
      if (identical(_activePreload, tracked)) {
        _activePreload = null;
      }
    });
    _activePreload = tracked;
    await tracked;
  }

  Future<void> _runPreload(int gen) async {
    if (gen != _gen || isDisposed() || !engine.capabilities.gapless) return;
    try {
      final target =
          isStopAfterArmed?.call() == true ? null : queue.peekNext();
      if (target != null && hasCurrentTrack != null && !hasCurrentTrack!()) {
        return;
      }
      await engine.preloadNext(target);
    } catch (e, st) {
      AppLogger.instance.warn(
        'PlaybackController',
        'Preloading the next track failed',
        e,
        st,
      );
      if (isDisposed()) return;
      emitError(AudioError(
        code: AudioErrorCode.engineFailure,
        message: 'Preloading the next track failed: $e',
        isFatal: false,
      ));
    }
  }
}
