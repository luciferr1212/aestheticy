import 'package:flutter/material.dart';

import '../../features/update/update_service.dart';
import '../glass/glass_button.dart';
import '../l10n/app_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Non-intrusive, dismissible, blur-free banner displayed inside [AppShell]
/// when a background auto-check discovers a signed newer release.
///
/// Never rendered as a modal and never mounted during mini-player mode.
class UpdateAvailableBanner extends StatelessWidget {
  /// Active update service.
  final UpdateService updateService;

  /// Called when the user selects "View" (navigates to Settings -> Updates).
  final VoidCallback onViewUpdates;

  /// Creates an [UpdateAvailableBanner].
  const UpdateAvailableBanner({
    super.key,
    required this.updateService,
    required this.onViewUpdates,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: updateService,
      builder: (context, _) {
        if (!updateService.shouldShowUpdateNotice) {
          return const SizedBox.shrink();
        }
        final state = updateService.state;
        if (state is! UpdateStateAvailable) {
          return const SizedBox.shrink();
        }

        return Padding(
          key: const Key('update_available_banner'),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s16,
              vertical: AppSpacing.s12,
            ),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppSpacing.r12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.system_update_alt,
                  size: 18,
                  color: AppColors.accent,
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Text(
                    context.t(
                      'updates.bannerAvailable',
                      args: {
                        'version': '\u2066${state.manifest.version}\u2069',
                      },
                    ),
                    style: AppTypography.bodyStrong.copyWith(
                      color: AppColors.text,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                GlassPillButton(
                  key: const Key('update_banner_view_button'),
                  label: context.t('updates.bannerViewAction'),
                  size: GlassButtonSize.small,
                  onPressed: () {
                    updateService.dismiss();
                    onViewUpdates();
                  },
                ),
                const SizedBox(width: AppSpacing.s8),
                GlassIconButton(
                  key: const Key('update_banner_dismiss_button'),
                  icon: Icons.close,
                  size: GlassButtonSize.small,
                  tooltip: context.t('common.close'),
                  semanticLabel: context.t('common.close'),
                  onPressed: updateService.dismiss,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
