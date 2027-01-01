import 'package:flutter/foundation.dart';

import '../../core/result.dart';
import '../../ui/audio_panels/eq_controller.dart';
import '../../ui/audio_panels/eq_store.dart';
import '../../ui/settings/audio_settings_applier.dart';
import '../../ui/settings/settings_store.dart';

/// UI-agnostic controller wrapping [EqController] and [AudioSettingsApplier]
/// for the UI v2 docked side panel EQ tab.
///
/// Introduces no new DSP logic: all mutations forward directly to the existing
/// equalizer controller and `AudioSettingsApplier.disableAllProcessing`.
class EqPanelController extends ChangeNotifier {
  /// Standard 10-band equalizer center-frequency labels (`EQ.dc.html` & `EqualizerPanelCard`).
  static const List<String> bandLabels = [
    '31',
    '62',
    '125',
    '250',
    '500',
    '1k',
    '2k',
    '4k',
    '8k',
    '16k',
  ];

  /// Minimum gain per band/preamp in dB.
  static const double minDb = -12.0;

  /// Maximum gain per band/preamp in dB.
  static const double maxDb = 12.0;

  /// Step resolution in dB (48 divisions across `-12..+12 dB`).
  static const double stepDb = 0.5;

  /// Underlying equalizer controller.
  final EqController eqController;

  /// Optional applier used to invoke `disableAllProcessing`.
  final AudioSettingsApplier? audioSettingsApplier;

  /// Optional settings store for observing ReplayGain processing state.
  final SettingsStore? settingsStore;

  bool _disposed = false;

  /// Creates an [EqPanelController].
  EqPanelController({
    required this.eqController,
    this.audioSettingsApplier,
    this.settingsStore,
  }) {
    eqController.addListener(_notify);
    settingsStore?.addListener(_notify);
  }

  /// Whether the active audio engine supports equalizer processing.
  bool get isSupported => eqController.engine.capabilities.equalizer;

  /// Whether the equalizer is currently enabled.
  bool get enabled => eqController.enabled;

  /// Current 10-band gains in dB (`-12.0..+12.0`).
  List<double> get gains => eqController.gains;

  /// Current pre-amplification gain in dB (`-12.0..+12.0`).
  double get preampDb => eqController.preampDb;

  /// Active preset identifier (`flat`, `warm`, `bassBoost`, `vocal`, `bright`,
  /// `custom`, or a saved custom preset name).
  String get presetId => eqController.presetId;

  /// Built-in equalizer presets from `eq_store.dart`.
  List<EqPreset> get builtInPresets => kBuiltInEqPresets;

  /// Saved user custom presets.
  List<CustomPreset> get customPresets => eqController.customPresets;

  /// Whether all DSP processing (EQ + ReplayGain) is currently disabled.
  bool get isAllProcessingDisabled {
    final rgMode = settingsStore?.settings.replayGainMode ?? 'off';
    return !enabled && rgMode == 'off';
  }

  /// Enables or disables equalizer processing.
  Future<AudioSettingsError?> setEnabled(bool value) async {
    if (_disposed) return null;
    return eqController.setEnabled(value);
  }

  /// Updates the gain in dB for band [index] (`0..9`).
  Future<AudioSettingsError?> setBand(int index, double db) async {
    if (_disposed) return null;
    return eqController.setBand(index, db);
  }

  /// Resets a single band at [index] back to `0.0 dB`.
  Future<AudioSettingsError?> resetBand(int index) => setBand(index, 0.0);

  /// Updates the preamp gain in dB.
  Future<AudioSettingsError?> setPreamp(double db) async {
    if (_disposed) return null;
    return eqController.setPreamp(db);
  }

  /// Applies a built-in or custom preset by [presetId].
  Future<AudioSettingsError?> applyPreset(String presetId) async {
    if (_disposed) return null;
    return eqController.applyPreset(presetId);
  }

  /// Resets all bands and preamp to `flat` (`0.0 dB`) while preserving [enabled].
  Future<AudioSettingsError?> reset() async {
    if (_disposed) return null;
    return eqController.reset();
  }

  /// Saves the current curve as a named custom preset, returning an error
  /// AppStrings key if validation fails, or `null` on success.
  String? saveCustomPreset(String name) {
    if (_disposed) return null;
    return eqController.saveCustomPreset(name);
  }

  /// Disables all active DSP processing (EQ + ReplayGain) via
  /// [AudioSettingsApplier.disableAllProcessing].
  Future<Result<void>> disableAllProcessing() async {
    if (_disposed) return const Ok(null);
    final applier = audioSettingsApplier;
    if (applier != null) {
      final result = await applier.disableAllProcessing(eq: eqController);
      _notify();
      return result;
    }
    final err = await eqController.setEnabled(false);
    if (err != null && err != AudioSettingsError.unsupported) {
      return Err(
        PlatformFailure(
          code: 'eq_disable_failed',
          messageKey: 'error.platformFailure',
          cause: err,
        ),
      );
    }
    return const Ok(null);
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    eqController.removeListener(_notify);
    settingsStore?.removeListener(_notify);
    super.dispose();
  }
}
