import 'package:flutter/widgets.dart';

import 'glass_quality.dart';

/// Controller coordinating active effective glass rendering tier and motion reduction.
class GlassController extends ChangeNotifier {
  GlassQuality _chosenQuality = GlassQuality.full;
  bool _reduceMotion = false;
  bool _reduceEffectsForBattery = false;

  /// Creates a [GlassController] with default [GlassQuality.full].
  GlassController({
    GlassQuality? quality,
    bool? reduceMotion,
    this._reduceEffectsForBattery = false,
  }) {
    if (quality != null) {
      _chosenQuality = quality;
    }
    if (reduceMotion != null) {
      _reduceMotion = reduceMotion;
    }
  }

  /// The user's chosen glass quality tier (not adjusted for battery state).
  GlassQuality get chosenQuality => _chosenQuality;

  /// The active effective glass quality tier.
  ///
  /// When battery reduction is active and [chosenQuality] is not
  /// [GlassQuality.off], returns [GlassQuality.light]. If the user chose
  /// [GlassQuality.off], it always stays [GlassQuality.off].
  GlassQuality get quality {
    if (_chosenQuality == GlassQuality.off) {
      return GlassQuality.off;
    }
    if (_reduceEffectsForBattery) {
      return GlassQuality.light;
    }
    return _chosenQuality;
  }

  set quality(GlassQuality value) {
    if (_chosenQuality != value) {
      _chosenQuality = value;
      notifyListeners();
    }
  }

  /// Whether animations and motion should be reduced or disabled by setting.
  bool get reduceMotion => _reduceMotion;
  set reduceMotion(bool value) {
    if (_reduceMotion != value) {
      _reduceMotion = value;
      notifyListeners();
    }
  }

  /// Runtime flag indicating battery-aware visual reduction is requested.
  bool get reduceEffectsForBattery => _reduceEffectsForBattery;
  set reduceEffectsForBattery(bool value) {
    if (_reduceEffectsForBattery != value) {
      _reduceEffectsForBattery = value;
      notifyListeners();
    }
  }

  /// Whether battery-aware reduction is actively reducing effects right now.
  bool get isBatteryEffectsReduced =>
      _reduceEffectsForBattery && _chosenQuality != GlassQuality.off;

  /// Whether decorative ambient animations should be paused or reduced.
  bool get pauseAmbientAnimations =>
      _reduceMotion || _reduceEffectsForBattery;
}

/// Inherited widget exposing [GlassController] to descendant widgets.
class GlassScope extends InheritedNotifier<GlassController> {
  /// Creates a [GlassScope].
  const GlassScope({
    super.key,
    required GlassController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Retrieves the [GlassController] from [context] and registers a dependency.
  static GlassController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<GlassScope>();
    assert(scope != null, 'No GlassScope found in context');
    return scope!.notifier!;
  }

  /// Retrieves the [GlassController] from [context] if present, registering a dependency.
  static GlassController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<GlassScope>()?.notifier;
  }

  /// Retrieves the [GlassController] from [context] without registering a dependency.
  static GlassController controllerOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<GlassScope>();
    assert(scope != null, 'No GlassScope found in context');
    return scope!.notifier!;
  }

  /// Convenience accessor returning the active effective [GlassQuality], or `null`
  /// when no [GlassScope] is present in [context].
  static GlassQuality? maybeQualityOf(BuildContext context) {
    return maybeOf(context)?.quality;
  }

  /// Convenience accessor returning the active effective [GlassQuality], listening for updates.
  static GlassQuality qualityOf(BuildContext context) {
    return maybeQualityOf(context) ?? GlassQuality.full;
  }
}
