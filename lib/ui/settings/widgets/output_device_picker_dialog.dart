import 'dart:async';

import 'package:flutter/material.dart';

import '../../../audio/audio_engine.dart';
import '../../../audio/audio_models.dart';
import '../../glass/glass_button.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../audio_settings_applier.dart';

/// Opens a calm dialog allowing the user to pick an audio output device.
Future<String?> showOutputDevicePickerDialog(
  BuildContext context, {
  required AudioEngine engine,
  required AudioSettingsApplier applier,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => OutputDevicePickerDialog(
      engine: engine,
      applier: applier,
    ),
  );
}

/// Dialog presenting available [AudioDevice] entries for quick switching.
class OutputDevicePickerDialog extends StatelessWidget {
  /// The audio engine providing live output devices.
  final AudioEngine engine;

  /// Transactional applier used to switch and persist the selected device.
  final AudioSettingsApplier applier;

  /// Creates an [OutputDevicePickerDialog].
  const OutputDevicePickerDialog({
    super.key,
    required this.engine,
    required this.applier,
  });

  @override
  Widget build(BuildContext context) {
    final settingsStore = applier.settingsStore;

    return Dialog(
      key: const Key('output_device_picker_dialog'),
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.r16),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 460),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.t('audio.devicePickerTitle'),
                      style: AppTypography.title,
                    ),
                  ),
                  GlassIconButton(
                    icon: Icons.refresh,
                    tooltip: context.t('settings.refreshDevices'),
                    semanticLabel: context.t('settings.refreshDevices'),
                    onPressed: () {
                      unawaited(engine.refreshDevices());
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListenableBuilder(
                  listenable: settingsStore,
                  builder: (context, _) {
                    final activeId = settingsStore.settings.outputDeviceId;
                    return StreamBuilder<List<AudioDevice>>(
                      stream: engine.devicesStream,
                      initialData: engine.devices,
                      builder: (context, snapshot) {
                        final devices =
                            snapshot.data ?? const [AudioDevice.auto];
                        return ListView.separated(
                          shrinkWrap: true,
                          itemCount: devices.length,
                          separatorBuilder: (_, _) => const Divider(
                            color: AppColors.borderSubtle,
                            height: 1,
                          ),
                          itemBuilder: (context, index) {
                            final device = devices[index];
                            final selected = device.id == activeId;
                            return InkWell(
                              key: Key('output_device_option_${device.id}'),
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.r10),
                              onTap: () async {
                                await applier.setDevice(device.id);
                                if (context.mounted) {
                                  Navigator.of(context).pop(device.id);
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      selected
                                          ? Icons.radio_button_checked
                                          : Icons.radio_button_unchecked,
                                      size: 18,
                                      color: selected
                                          ? AppColors.accent
                                          : AppColors.textMuted,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        device.name,
                                        style: AppTypography.body.copyWith(
                                          color: selected
                                              ? AppColors.text
                                              : AppColors.textSecondary,
                                          fontWeight: selected
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  key: const Key('output_device_picker_close'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(context.t('audio.devicePickerClose')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
