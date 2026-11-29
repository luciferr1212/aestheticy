import 'package:flutter/material.dart';

import '../../../features/collections/user_collections.dart';
import '../../../features/smart_playlists/smart_playlist_models.dart';
import '../../glass/glass_button.dart';
import '../../l10n/app_strings.dart';
import '../../l10n/number_format.dart';
import '../../shell/app_navigator.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../smart_playlist_editor_sheet.dart';

/// Compact horizontal section displaying built-in and user smart playlists
/// above the manual playlists area on [PlaylistsView].
class SmartPlaylistsSection extends StatelessWidget {
  /// User collections store.
  final UserCollections collections;

  /// Navigation coordinator.
  final AppNavigator navigator;

  /// Creates a [SmartPlaylistsSection].
  const SmartPlaylistsSection({
    super.key,
    required this.collections,
    required this.navigator,
  });

  @override
  Widget build(BuildContext context) {
    final items = collections.smartPlaylists;
    final isReadOnly = collections.isReadOnly;

    if (isReadOnly && items.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      key: const Key('smart_playlists_section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.t('smartPlaylists.sectionTitle'),
                style: AppTypography.title.copyWith(color: AppColors.text),
              ),
            ),
            if (!isReadOnly)
              GlassPillButton(
                key: const Key('new_smart_playlist_button'),
                label: context.t('smartPlaylists.new'),
                leadingIcon: Icons.auto_awesome_rounded,
                size: GlassButtonSize.small,
                onPressed: () => SmartPlaylistEditorSheet.show(
                  context,
                  collections: collections,
                ),
              ),
          ],
        ),
        if (items.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 88,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final sp = items[index];
                return _SmartPlaylistCard(
                  key: Key('smart_playlist_card_${sp.id}'),
                  smartPlaylist: sp,
                  isReadOnly: isReadOnly,
                  onTap: () => navigator.openSmartPlaylistDetail(
                    sp.id,
                    smartPlaylist: sp,
                  ),
                  onEdit: () => SmartPlaylistEditorSheet.show(
                    context,
                    collections: collections,
                    existing: sp,
                  ),
                  onDuplicate: () {
                    final baseName = localizedSmartPlaylistName(context, sp);
                    final copyLabel = context.t('smartPlaylists.copySuffix');
                    SmartPlaylistEditorSheet.show(
                      context,
                      collections: collections,
                      initialName: '$baseName ($copyLabel)',
                      initialRules: sp.rules,
                    );
                  },
                  onToggleHide: () => collections.setSmartPlaylistHidden(
                    sp.id,
                    !sp.isHidden,
                  ),
                  onDelete: () => _confirmDelete(context, sp),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, SmartPlaylist sp) async {
    final name = localizedSmartPlaylistName(context, sp);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.t('smartPlaylists.deleteConfirmTitle')),
        content: Text(
          ctx.t('smartPlaylists.deleteConfirmBody', args: {'name': name}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.t('common.cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.t('smartPlaylists.delete')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await collections.deleteSmartPlaylist(sp.id);
    }
  }
}

class _SmartPlaylistCard extends StatelessWidget {
  final SmartPlaylist smartPlaylist;
  final bool isReadOnly;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onToggleHide;
  final VoidCallback onDelete;

  const _SmartPlaylistCard({
    super.key,
    required this.smartPlaylist,
    required this.isReadOnly,
    required this.onTap,
    required this.onEdit,
    required this.onDuplicate,
    required this.onToggleHide,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final displayName = localizedSmartPlaylistName(context, smartPlaylist);
    final isInvalid = smartPlaylist.hasInvalidRules;
    final subtitle = isInvalid
        ? context.t('smartPlaylists.cantLoadRules')
        : context.t('playlist.trackCount', args: {
            'count': context.formatCountLocalized(smartPlaylist.trackCount),
          });

    return SizedBox(
      width: 224,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(AppSpacing.r12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 6, 10),
          decoration: BoxDecoration(
            color: AppColors.fillGlass,
            borderRadius: BorderRadius.circular(AppSpacing.r12),
            border: Border.all(
              color: isInvalid ? AppColors.border : AppColors.borderSubtle,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.r10),
                ),
                child: Icon(
                  isInvalid
                      ? Icons.warning_amber_rounded
                      : Icons.auto_awesome_rounded,
                  size: 20,
                  color: isInvalid ? AppColors.textMuted : AppColors.accentSoft,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BidiText(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyStrong.copyWith(
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        color: isInvalid
                            ? AppColors.textMuted
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isReadOnly)
                PopupMenuButton<String>(
                  key: Key('smart_playlist_menu_${smartPlaylist.id}'),
                  icon: const Icon(Icons.more_vert, size: 18),
                  onSelected: (action) {
                    switch (action) {
                      case 'edit':
                        onEdit();
                      case 'duplicate':
                        onDuplicate();
                      case 'hide':
                        onToggleHide();
                      case 'delete':
                        onDelete();
                    }
                  },
                  itemBuilder: (ctx) => [
                    if (!smartPlaylist.isBuiltIn && !isInvalid)
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(ctx.t('smartPlaylists.edit')),
                      ),
                    if (!isInvalid)
                      PopupMenuItem(
                        value: 'duplicate',
                        child: Text(ctx.t('smartPlaylists.duplicate')),
                      ),
                    if (smartPlaylist.isBuiltIn)
                      PopupMenuItem(
                        value: 'hide',
                        child: Text(ctx.t('smartPlaylists.hide')),
                      ),
                    if (!smartPlaylist.isBuiltIn)
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(ctx.t('smartPlaylists.delete')),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
