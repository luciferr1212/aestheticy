import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Calm non-blurred overlay shown over the main window while dragging files or
/// folders onto the app.
class DropOverlay extends StatefulWidget {
  /// Whether a drag session is currently hovering over the main window.
  final bool isDragging;

  /// Whether animations should be disabled.
  final bool reduceMotion;

  /// Calm non-blurred overlay shown over the main window while dragging files or
  /// folders onto the app.
  const DropOverlay({
    super.key,
    required this.isDragging,
    required this.reduceMotion,
  });

  /// Shows a localized confirmation dialog asking whether to add [folderName]
  /// to the music library.
  static Future<bool> confirmAddFolder(
    BuildContext context, {
    required String folderName,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(dialogContext.t('drop.addFolderTitle')),
          content: Text(
            dialogContext.t(
              'drop.addFolderMessage',
              args: {'name': folderName},
            ),
          ),
          actions: [
            TextButton(
              key: const Key('drop_folder_confirm_cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.t('common.cancel')),
            ),
            TextButton(
              key: const Key('drop_folder_confirm_add'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(dialogContext.t('drop.addAction')),
            ),
          ],
        );
      },
    );
    return confirmed == true;
  }

  @override
  State<DropOverlay> createState() => _DropOverlayState();
}

class _DropOverlayState extends State<DropOverlay> {
  static const Duration _animDuration = Duration(milliseconds: 140);

  late bool _mountedVisible;

  @override
  void initState() {
    super.initState();
    _mountedVisible = widget.isDragging;
  }

  @override
  void didUpdateWidget(DropOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isDragging) {
      _mountedVisible = true;
    } else if (widget.reduceMotion) {
      _mountedVisible = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_mountedVisible && !widget.isDragging) {
      return const SizedBox.shrink();
    }

    final duration = widget.reduceMotion ? Duration.zero : _animDuration;

    return IgnorePointer(
      child: AnimatedOpacity(
        key: const Key('drop_overlay'),
        opacity: widget.isDragging ? 1.0 : 0.0,
        duration: duration,
        curve: Curves.easeOut,
        onEnd: () {
          if (!widget.isDragging && mounted && _mountedVisible) {
            setState(() => _mountedVisible = false);
          }
        },
        child: ColoredBox(
          color: const Color(0x9E0F1115),
          child: Center(
            child: AnimatedScale(
              scale: widget.isDragging ? 1.0 : 0.96,
              duration: duration,
              curve: Curves.easeOut,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s24,
                  vertical: AppSpacing.s16,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.r22),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.library_music_outlined,
                      size: 28,
                      color: AppColors.accent,
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    Text(
                      context.t('drop.overlayLabel'),
                      textAlign: TextAlign.center,
                      style: AppTypography.title.copyWith(
                        color: AppColors.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
