import 'dart:async';

import 'package:flutter/material.dart';

import '../../../features/update/app_version_value.dart';
import '../../../features/update/update_manifest.dart';
import '../../../features/update/update_service.dart';
import '../../glass/glass_button.dart';
import '../../l10n/app_strings.dart';
import '../../l10n/number_format.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../update/update_scope.dart';
import '../app_settings.dart';
import '../settings_store.dart';
import 'settings_components.dart';

/// Settings -> Updates card showing current version, auto-check toggle, manual
/// check button, signed release notes preview, opt-in download/install actions,
/// portable download-page fallback, and calm privacy note.
class SettingsUpdatesSection extends StatelessWidget {
  /// Persistent settings store.
  final SettingsStore settingsStore;

  /// Current settings snapshot.
  final AppSettings settings;

  /// Optional explicit update service (falls back to [UpdateScope.maybeOf]).
  final UpdateService? updateService;

  /// Creates a [SettingsUpdatesSection].
  const SettingsUpdatesSection({
    super.key,
    required this.settingsStore,
    required this.settings,
    this.updateService,
  });

  @override
  Widget build(BuildContext context) {
    final service = updateService ?? UpdateScope.maybeOf(context);
    if (service == null) {
      return _buildCard(
        context,
        service: null,
        state: const UpdateStateNotConfigured(),
        versionLabel: kAppVersionFallback,
      );
    }
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        return _buildCard(
          context,
          service: service,
          state: service.state,
          versionLabel: service.currentVersion.fullVersion,
        );
      },
    );
  }

  Widget _buildCard(
    BuildContext context, {
    required UpdateService? service,
    required UpdateState state,
    required String versionLabel,
  }) {
    final canCheckNow = service != null &&
        service.isConfigured &&
        state is! UpdateStateChecking &&
        state is! UpdateStateDownloading &&
        state is! UpdateStateInstalling &&
        !(state is UpdateStateError && state.fatalRestartRequired);

    final UpdateManifest? activeManifest = switch (state) {
      UpdateStateAvailable(:final manifest) => manifest,
      UpdateStateDownloading(:final manifest) => manifest,
      UpdateStateReadyToInstall(:final manifest) => manifest,
      UpdateStateInstalling(:final manifest) => manifest,
      UpdateStateError(:final manifest) => manifest,
      _ => null,
    };

    return SettingsCard(
      key: const Key('settings_updates_section'),
      title: context.t('settings.sectionUpdates'),
      children: [
        // Current version (version number always LTR)
        SettingsRow(
          title: context.t('updates.currentVersion'),
          control: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              versionLabel,
              key: const Key('settings_updates_current_version'),
              style: AppTypography.bodyStrong.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
        const Divider(color: AppColors.borderSubtle, height: 24),

        // Auto-check toggle
        SettingsRow(
          title: context.t('updates.autoCheck'),
          description: context.t('updates.autoCheckSubtitle'),
          control: Switch(
            key: const Key('settings_updates_auto_check_switch'),
            value: settings.updateAutoCheckEnabled,
            activeThumbColor: AppColors.accent,
            onChanged: (val) {
              settingsStore
                  .update((s) => s.copyWith(updateAutoCheckEnabled: val));
            },
          ),
        ),
        const Divider(color: AppColors.borderSubtle, height: 24),

        // Status line + Check now button
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: _StatusLine(state: state),
            ),
            const SizedBox(width: AppSpacing.s16),
            GlassPillButton(
              key: const Key('settings_updates_check_now_button'),
              label: context.t('updates.checkNow'),
              onPressed: canCheckNow ? () => unawaited(service.checkNow()) : null,
            ),
          ],
        ),

        // Fatal launch-after-shutdown notice (calm danger banner)
        if (state is UpdateStateError && state.fatalRestartRequired) ...[
          const SizedBox(height: AppSpacing.s12),
          Container(
            key: const Key('settings_updates_fatal_restart_notice'),
            padding: const EdgeInsets.all(AppSpacing.s12),
            decoration: BoxDecoration(
              color: AppColors.fillControl,
              borderRadius: BorderRadius.circular(AppSpacing.r10),
              border: Border.all(color: AppColors.danger),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 18,
                  color: AppColors.danger,
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: Text(
                    context.t('updates.errorInstallLaunch'),
                    style: AppTypography.caption.copyWith(
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Release notes & opt-in actions when an update manifest is active
        if (activeManifest != null && service != null) ...[
          const SizedBox(height: AppSpacing.s16),
          if (activeManifest.notes.trim().isNotEmpty) ...[
            Text(
              context.t('updates.releaseNotesTitle'),
              style: AppTypography.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            Container(
              key: const Key('settings_updates_notes_box'),
              padding: const EdgeInsets.all(AppSpacing.s12),
              decoration: BoxDecoration(
                color: AppColors.fillControl,
                borderRadius: BorderRadius.circular(AppSpacing.r10),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 156),
                child: SingleChildScrollView(
                  child: Text(
                    activeManifest.notes,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.text,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
          ],
          _UpdateActionsArea(
            service: service,
            state: state,
            manifest: activeManifest,
          ),
        ],

        const Divider(color: AppColors.borderSubtle, height: 24),

        // Privacy note
        Row(
          key: const Key('settings_updates_privacy_note'),
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(
              Icons.lock_outline,
              size: 14,
              color: AppColors.textMuted,
            ),
            const SizedBox(width: AppSpacing.s8),
            Expanded(
              child: Text(
                context.t('updates.privacyNote'),
                style: AppTypography.caption.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatusLine extends StatelessWidget {
  final UpdateState state;

  const _StatusLine({required this.state});

  @override
  Widget build(BuildContext context) {
    final (String text, Color color) = switch (state) {
      UpdateStateNotConfigured() => (
          context.t('updates.statusNotConfigured'),
          AppColors.textMuted,
        ),
      UpdateStateIdle() => (
          context.t('updates.statusIdle'),
          AppColors.textSecondary,
        ),
      UpdateStateChecking() => (
          context.t('updates.statusChecking'),
          AppColors.textSecondary,
        ),
      UpdateStateUpToDate() => (
          context.t('updates.statusUpToDate'),
          AppColors.success,
        ),
      UpdateStateAvailable(:final manifest) => (
          context.t(
            'updates.statusAvailable',
            args: {'version': '\u2066${manifest.version}\u2069'},
          ),
          AppColors.accent,
        ),
      UpdateStateDownloading(:final manifest) => (
          context.t(
            'updates.statusDownloading',
            args: {'version': '\u2066${manifest.version}\u2069'},
          ),
          AppColors.accent,
        ),
      UpdateStateReadyToInstall(:final manifest) => (
          context.t(
            'updates.statusReadyToInstall',
            args: {'version': '\u2066${manifest.version}\u2069'},
          ),
          AppColors.success,
        ),
      UpdateStateInstalling(:final manifest) => (
          context.t(
            'updates.statusInstalling',
            args: {'version': '\u2066${manifest.version}\u2069'},
          ),
          AppColors.accent,
        ),
      UpdateStateError(:final code) => (
          _errorText(context, code),
          AppColors.danger,
        ),
    };

    return Text(
      text,
      key: const Key('settings_updates_status_text'),
      style: AppTypography.bodyStrong.copyWith(color: color),
    );
  }

  static String _errorText(BuildContext context, UpdateErrorCode code) {
    return switch (code) {
      UpdateErrorCode.networkError => context.t('updates.errorNetwork'),
      UpdateErrorCode.verificationFailed =>
        context.t('updates.errorVerification'),
      UpdateErrorCode.downloadFailed => context.t('updates.errorDownload'),
      UpdateErrorCode.hashMismatch => context.t('updates.errorHashMismatch'),
      UpdateErrorCode.notInstalledBuild => context.t('updates.errorPortable'),
      UpdateErrorCode.installLaunchFailed =>
        context.t('updates.errorInstallLaunch'),
      UpdateErrorCode.openPageFailed => context.t('updates.errorOpenPage'),
    };
  }
}

class _UpdateActionsArea extends StatelessWidget {
  final UpdateService service;
  final UpdateState state;
  final UpdateManifest manifest;

  const _UpdateActionsArea({
    required this.service,
    required this.state,
    required this.manifest,
  });

  @override
  Widget build(BuildContext context) {
    if (state is UpdateStateDownloading) {
      final downloading = state as UpdateStateDownloading;
      final progress = downloading.progress;
      final percentInt = progress != null ? (progress * 100).round() : null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.r10),
                  child: LinearProgressIndicator(
                    key: const Key('settings_updates_progress_bar'),
                    value: progress,
                    minHeight: 6,
                    color: AppColors.accent,
                    backgroundColor: AppColors.borderSubtle,
                  ),
                ),
              ),
              if (percentInt != null) ...[
                const SizedBox(width: AppSpacing.s12),
                Text(
                  context.t(
                    'updates.downloadProgress',
                    args: {
                      'percent': context.formatCountLocalized(percentInt),
                    },
                  ),
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              const SizedBox(width: AppSpacing.s12),
              GlassPillButton(
                key: const Key('settings_updates_cancel_button'),
                label: context.t('common.cancel'),
                size: GlassButtonSize.small,
                onPressed: service.cancelDownload,
              ),
            ],
          ),
        ],
      );
    }

    if (state is UpdateStateInstalling) {
      return const LinearProgressIndicator(
        minHeight: 4,
        color: AppColors.accent,
        backgroundColor: AppColors.borderSubtle,
      );
    }

    if (state is UpdateStateError &&
        (state as UpdateStateError).fatalRestartRequired) {
      return const SizedBox.shrink();
    }

    if (state is UpdateStateReadyToInstall) {
      return Wrap(
        spacing: AppSpacing.s8,
        runSpacing: AppSpacing.s8,
        children: [
          GlassPillButton(
            key: const Key('settings_updates_install_button'),
            label: context.t('updates.installAndRestartAction'),
            onPressed: () => _confirmAndInstall(context),
          ),
          GlassPillButton(
            key: const Key('settings_updates_skip_button'),
            label: context.t('updates.skipVersionAction'),
            onPressed: () => service.skipVersion(manifest.appVersion.fullVersion),
          ),
        ],
      );
    }

    // Available or retryable error with manifest
    return Wrap(
      spacing: AppSpacing.s8,
      runSpacing: AppSpacing.s8,
      children: [
        if (service.isInstalledBuild)
          GlassPillButton(
            key: const Key('settings_updates_download_button'),
            label: context.t('updates.downloadAction'),
            onPressed: () => unawaited(service.downloadAndVerify()),
          )
        else
          GlassPillButton(
            key: const Key('settings_updates_open_page_button'),
            label: context.t('updates.openDownloadPageAction'),
            onPressed: () => unawaited(service.openDownloadPage()),
          ),
        GlassPillButton(
          key: const Key('settings_updates_skip_button'),
          label: context.t('updates.skipVersionAction'),
          onPressed: () => service.skipVersion(manifest.appVersion.fullVersion),
        ),
      ],
    );
  }

  Future<void> _confirmAndInstall(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('updates_install_confirm_dialog'),
          backgroundColor: AppColors.surface,
          title: Text(
            dialogContext.t('updates.installConfirmTitle'),
            style: AppTypography.title,
          ),
          content: Text(
            dialogContext.t('updates.installConfirmBody'),
            style: AppTypography.body.copyWith(color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              key: const Key('updates_install_cancel_button'),
              autofocus: true,
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.t('common.cancel')),
            ),
            TextButton(
              key: const Key('updates_install_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(dialogContext.t('updates.installAndRestartAction')),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      unawaited(service.installAndRestart());
    }
  }
}
