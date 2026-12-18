import 'dart:async';

import 'package:flutter/material.dart';

import '../../../diagnostics/app_logger.dart';
import '../../../library/folder_availability_service.dart';
import '../../../library/library_health_service.dart';
import '../../../library/library_repository.dart';
import '../../../library/scan_service.dart';
import '../../glass/glass_button.dart';
import '../../l10n/app_strings.dart';
import '../../l10n/number_format.dart';
import '../../library/folder_availability_scope.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../app_settings.dart';
import '../settings_store.dart';
import 'settings_components.dart';

/// Displays library watcher toggle, per-folder health metrics/actions, and a
/// paginated read-only list of indexed tracks whose files are missing on disk.
class SettingsLibraryHealthControls extends StatefulWidget {
  final LibraryRepository repository;
  final SettingsStore settingsStore;
  final AppSettings settings;
  final ScanService? scanService;
  final FolderAvailabilityService? availabilityService;
  final bool Function(String path)? fileExistsOverride;

  const SettingsLibraryHealthControls({
    super.key,
    required this.repository,
    required this.settingsStore,
    required this.settings,
    this.scanService,
    this.availabilityService,
    this.fileExistsOverride,
  });

  @override
  State<SettingsLibraryHealthControls> createState() =>
      _SettingsLibraryHealthControlsState();
}

class _SettingsLibraryHealthControlsState
    extends State<SettingsLibraryHealthControls> {
  static const int _missingPageSize = 200;

  LibraryHealthReport _report = LibraryHealthReport();
  bool _isLoading = true;
  int _visibleMissingLimit = _missingPageSize;
  int? _busyFolderId;
  FolderAvailabilityService? _observedAvailability;

  @override
  void initState() {
    super.initState();
    widget.scanService?.addListener(_onServiceChanged);
    unawaited(_loadReport());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextAvailability =
        widget.availabilityService ?? FolderAvailabilityScope.maybeOf(context);
    if (!identical(_observedAvailability, nextAvailability)) {
      _observedAvailability?.removeListener(_onServiceChanged);
      _observedAvailability = nextAvailability;
      _observedAvailability?.addListener(_onServiceChanged);
    }
  }

  @override
  void didUpdateWidget(covariant SettingsLibraryHealthControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.scanService, widget.scanService)) {
      oldWidget.scanService?.removeListener(_onServiceChanged);
      widget.scanService?.addListener(_onServiceChanged);
    }
    if (!identical(oldWidget.repository, widget.repository) ||
        !identical(oldWidget.availabilityService, widget.availabilityService)) {
      final nextAvailability = widget.availabilityService ??
          FolderAvailabilityScope.maybeOf(context);
      if (!identical(_observedAvailability, nextAvailability)) {
        _observedAvailability?.removeListener(_onServiceChanged);
        _observedAvailability = nextAvailability;
        _observedAvailability?.addListener(_onServiceChanged);
      }
      unawaited(_loadReport());
    }
  }

  @override
  void dispose() {
    widget.scanService?.removeListener(_onServiceChanged);
    _observedAvailability?.removeListener(_onServiceChanged);
    super.dispose();
  }

  void _onServiceChanged() {
    if (!mounted) return;
    unawaited(_loadReport());
  }

  int _reportRequestToken = 0;

  Future<void> _loadReport() async {
    final token = ++_reportRequestToken;
    try {
      final availability = widget.availabilityService ?? _observedAvailability;
      final report = await buildLibraryHealthReport(
        repository: widget.repository,
        availabilityService: availability,
        fileExists: widget.fileExistsOverride,
      );
      if (!mounted || token != _reportRequestToken) return;
      setState(() {
        _report = report;
        _isLoading = false;
      });
    } catch (e, st) {
      AppLogger.instance.warn(
        'LibraryHealth',
        'Failed loading library health report',
        e,
        st,
      );
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _rescanFolder(FolderHealthItem folder) async {
    final scanService = widget.scanService;
    if (scanService == null) return;
    setState(() => _busyFolderId = folder.folderId);
    try {
      await scanService.rescanFolder(folder.folderId);
    } catch (e, st) {
      AppLogger.instance.warn(
        'LibraryHealth',
        'Rescan failed for folder ${folder.folderId}',
        e,
        st,
      );
    } finally {
      if (mounted) {
        setState(() => _busyFolderId = null);
        await _loadReport();
      }
    }
  }

  Future<void> _confirmAndRemoveMissing(FolderHealthItem folder) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            dialogContext.t('settings.libraryHealthRemoveMissingTitle'),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dialogContext.t(
                  'settings.libraryHealthRemoveMissingConfirm',
                  args: {
                    'count': dialogContext.formatCountLocalized(
                      folder.missingCount,
                    ),
                  },
                ),
              ),
              const SizedBox(height: 8),
              Text(
                dialogContext.t('settings.libraryHealthRemoveMissingNote'),
                style: AppTypography.caption.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('library_health_remove_cancel_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.t('common.cancel')),
            ),
            TextButton(
              key: const Key('library_health_remove_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                dialogContext.t('settings.libraryHealthRemoveMissing'),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyFolderId = folder.folderId);
    try {
      var removed = 0;
      if (widget.scanService != null) {
        removed =
            await widget.scanService!.removeMissingTracksForFolder(folder.folderId);
      } else if (folder.missingPaths.isNotEmpty) {
        await widget.repository.removeTracksByPath(folder.missingPaths);
        await widget.repository.reconcileTrackIdentities(
          markUnmatchedMissing: true,
        );
        await widget.repository.rebuildArtistLinks();
        removed = folder.missingPaths.length;
      }

      if (mounted && removed > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.t(
                'settings.libraryHealthRemoveMissingSuccess',
                args: {'count': context.formatCountLocalized(removed)},
              ),
            ),
          ),
        );
      }
    } catch (e, st) {
      AppLogger.instance.error(
        'LibraryHealth',
        'Failed removing missing tracks for folder ${folder.folderId}',
        e,
        st,
      );
    } finally {
      if (mounted) {
        setState(() => _busyFolderId = null);
        await _loadReport();
      }
    }
  }

  String _formatScanTime(BuildContext context, DateTime? timestamp) {
    if (timestamp == null) {
      return context.t('settings.libraryHealthNeverScanned');
    }
    final local = timestamp.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return context.t(
      'settings.libraryHealthLastScan',
      args: {'time': '$y-$m-$d $hh:$mm'},
    );
  }

  String _statusLabel(BuildContext context, FolderStatus status) {
    return switch (status) {
      FolderStatus.available =>
        context.t('settings.libraryHealthStatusAvailable'),
      FolderStatus.unavailable =>
        context.t('settings.libraryHealthStatusUnavailable'),
      FolderStatus.needsReview =>
        context.t('settings.libraryHealthStatusNeedsReview'),
    };
  }

  Color _statusColor(FolderStatus status) {
    return switch (status) {
      FolderStatus.available => AppColors.textSecondary,
      FolderStatus.unavailable => Colors.amber,
      FolderStatus.needsReview => Colors.orangeAccent,
    };
  }

  @override
  Widget build(BuildContext context) {
    final totalMissing = _report.missingTracks.length;
    final visibleMissingCount = totalMissing > _visibleMissingLimit
        ? _visibleMissingLimit
        : totalMissing;
    final visibleMissingTracks =
        _report.missingTracks.take(visibleMissingCount).toList(growable: false);
    final isScanning = widget.scanService?.isScanning ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Divider(height: 1, thickness: 1, color: AppColors.borderSubtle),
        ),
        SettingsRow(
          title: context.t('settings.watchLibraryFolders'),
          description: context.t('settings.watchLibraryFoldersSubtitle'),
          control: Switch(
            key: const Key('settings_watch_folders_switch'),
            value: widget.settings.watchLibraryFolders,
            onChanged: (value) {
              widget.settingsStore.update(
                (s) => s.copyWith(watchLibraryFolders: value),
              );
            },
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Divider(height: 1, thickness: 1, color: AppColors.borderSubtle),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 8),
          child: Text(
            context.t('settings.libraryHealthTitle'),
            style: AppTypography.bodyStrong.copyWith(
              color: AppColors.text,
            ),
          ),
        ),
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(minHeight: 2),
          )
        else if (_report.folders.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              context.t('settings.libraryHealthEmpty'),
              style: AppTypography.caption.copyWith(color: AppColors.textMuted),
            ),
          )
        else ...[
          for (final folder in _report.folders) ...[
            _FolderHealthRow(
              key: Key('library_health_folder_${folder.folderId}'),
              folder: folder,
              statusLabel: _statusLabel(context, folder.status),
              statusColor: _statusColor(folder.status),
              lastScanLabel: _formatScanTime(context, folder.lastScanAt),
              isBusy: isScanning || _busyFolderId == folder.folderId,
              canRescan: widget.scanService != null &&
                  !isScanning &&
                  _busyFolderId == null,
              showRemoveMissing: folder.status != FolderStatus.unavailable &&
                  (folder.missingCount > 0 ||
                      folder.status == FolderStatus.needsReview),
              onRescan: () => _rescanFolder(folder),
              onRemoveMissing: () => _confirmAndRemoveMissing(folder),
            ),
            const SizedBox(height: 8),
          ],
          if (totalMissing > 0) ...[
            const SizedBox(height: 8),
            Text(
              context.t(
                'settings.libraryHealthMissingFilesTitle',
                args: {'count': context.formatCountLocalized(totalMissing)},
              ),
              style: AppTypography.caption.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < visibleMissingTracks.length; i++)
              Padding(
                key: Key('library_health_missing_row_$i'),
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  visibleMissingTracks[i].track.path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            if (visibleMissingCount < totalMissing) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: GlassPillButton(
                  key: const Key('library_health_show_more_button'),
                  label: context.t('settings.libraryHealthShowMore'),
                  onPressed: () {
                    setState(() {
                      _visibleMissingLimit += _missingPageSize;
                    });
                  },
                ),
              ),
            ],
          ],
        ],
      ],
    );
  }
}

class _FolderHealthRow extends StatelessWidget {
  final FolderHealthItem folder;
  final String statusLabel;
  final Color statusColor;
  final String lastScanLabel;
  final bool isBusy;
  final bool canRescan;
  final bool showRemoveMissing;
  final VoidCallback onRescan;
  final VoidCallback onRemoveMissing;

  const _FolderHealthRow({
    super.key,
    required this.folder,
    required this.statusLabel,
    required this.statusColor,
    required this.lastScanLabel,
    required this.isBusy,
    required this.canRescan,
    required this.showRemoveMissing,
    required this.onRescan,
    required this.onRemoveMissing,
  });

  @override
  Widget build(BuildContext context) {
    final trackCountText = context.t(
      'settings.libraryHealthTrackCount',
      args: {'count': context.formatCountLocalized(folder.trackCount)},
    );
    final missingCountText = context.t(
      'settings.libraryHealthMissingCount',
      args: {'count': context.formatCountLocalized(folder.missingCount)},
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.r10),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      folder.path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body.copyWith(color: AppColors.text),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                key: Key('library_health_status_${folder.folderId}'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: statusColor.withValues(alpha: 0.6)),
                ),
                child: Text(
                  statusLabel,
                  style: AppTypography.micro.copyWith(color: statusColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                trackCountText,
                style: AppTypography.caption.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                lastScanLabel,
                style: AppTypography.caption.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              Text(
                missingCountText,
                style: AppTypography.caption.copyWith(
                  color: folder.missingCount > 0
                      ? Colors.orangeAccent
                      : AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              GlassPillButton(
                key: Key('library_health_rescan_${folder.folderId}'),
                label: context.t('settings.libraryHealthRescan'),
                onPressed: canRescan ? onRescan : null,
              ),
              if (showRemoveMissing)
                GlassPillButton(
                  key: Key('library_health_remove_missing_${folder.folderId}'),
                  label: context.t('settings.libraryHealthRemoveMissing'),
                  onPressed: isBusy ? null : onRemoveMissing,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
