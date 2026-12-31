/// Race-safe asynchronous cover palette loader and state holder.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../diagnostics/app_logger.dart';
import '../../ui/now_playing/cover_palette.dart';

/// Asynchronous function that resolves a [CoverPalette] for [coverKey].
typedef CoverPaletteLoader = Future<CoverPalette> Function(String? coverKey);

/// Loads and caches the active [CoverPalette] for a cover key while discarding
/// stale out-of-order results and ignoring completions after [dispose].
class CoverPaletteController extends ChangeNotifier {
  final CoverPaletteLoader _loader;

  final List<StreamSubscription<String?>> _subs = [];
  String? _coverKey;
  bool _hasRequestedKey = false;
  CoverPalette? _palette;
  int _requestToken = 0;
  bool _disposed = false;

  /// Creates a [CoverPaletteController].
  ///
  /// When [coverKeyStream] is provided, incoming keys are forwarded to
  /// [setCoverKey]. When [initialCoverKey] is provided, loading begins right away.
  CoverPaletteController({
    String? initialCoverKey,
    Stream<String?>? coverKeyStream,
    CoverPaletteLoader? paletteLoader,
    CoverPalette? initialPalette,
  })  : _loader = paletteLoader ?? paletteForCover,
        _palette = initialPalette {
    if (coverKeyStream != null) {
      _subs.add(
        coverKeyStream.listen((key) {
          unawaited(setCoverKey(key));
        }),
      );
    }
    if (initialCoverKey != null) {
      unawaited(setCoverKey(initialCoverKey));
    }
  }

  /// Most recently requested cover key, if any.
  String? get coverKey => _coverKey;

  /// Most recently resolved palette, or `null` when cleared or not yet loaded.
  CoverPalette? get palette => _palette;

  /// Whether this controller has been disposed.
  bool get isDisposed => _disposed;

  /// Requests palette extraction for [key].
  ///
  /// Repeated calls with the same [key] are ignored so a cover is only loaded
  /// once. Newer calls invalidate any in-flight load via a request token.
  Future<void> setCoverKey(String? key) async {
    if (_disposed) return;

    final normalized = (key == null || key.isEmpty) ? null : key;
    if (_hasRequestedKey && normalized == _coverKey) {
      return;
    }

    _hasRequestedKey = true;
    _coverKey = normalized;
    final token = ++_requestToken;

    if (normalized == null) {
      if (_palette != null) {
        _palette = null;
        notifyListeners();
      }
      return;
    }

    try {
      final resolved = await _loader(normalized);
      if (_disposed || token != _requestToken) return;
      if (_palette != resolved) {
        _palette = resolved;
        notifyListeners();
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'CoverPaletteController',
        'Palette extraction failed; using fallback',
        e,
        st,
      );
      if (_disposed || token != _requestToken) return;
      if (_palette != CoverPalette.fallback) {
        _palette = CoverPalette.fallback;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _requestToken++;
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    super.dispose();
  }
}
