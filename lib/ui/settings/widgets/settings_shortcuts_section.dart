import 'dart:async';

import 'package:flutter/material.dart' hide ShortcutRegistry;

import '../../../diagnostics/app_logger.dart';
import '../../glass/glass_button.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../app_shortcuts.dart';
import '../settings_store.dart';
import '../shortcut_registry.dart';
import '../shortcuts_cheat_sheet_dialog.dart';
import 'settings_components.dart';

/// Settings card for viewing, recording, resetting, and resolving conflicts on
/// customizable keyboard shortcuts.
class SettingsShortcutsSection extends StatefulWidget {
  /// Persistent settings store holding user shortcut overrides.
  final SettingsStore settingsStore;

  /// Creates a [SettingsShortcutsSection].
  const SettingsShortcutsSection({
    super.key,
    required this.settingsStore,
  });

  @override
  State<SettingsShortcutsSection> createState() =>
      _SettingsShortcutsSectionState();
}

class _SettingsShortcutsSectionState extends State<SettingsShortcutsSection> {
  final FocusNode _recordFocusNode = FocusNode();
  String? _recordingActionId;
  String? _statusErrorKey;
  bool _isConflictDialogOpen = false;

  @override
  void dispose() {
    _recordFocusNode.dispose();
    super.dispose();
  }

  void _startRecording(String actionId) {
    setState(() {
      _recordingActionId = actionId;
      _statusErrorKey = null;
    });
    _recordFocusNode.requestFocus();
  }

  void _stopRecording({String? errorKey}) {
    if (!mounted) return;
    setState(() {
      _recordingActionId = null;
      _statusErrorKey = errorKey;
    });
  }

  KeyEventResult _handleRecordKeyEvent(FocusNode node, KeyEvent event) {
    final activeId = _recordingActionId;
    if (activeId == null) return KeyEventResult.ignored;

    final result = ShortcutRegistry.interpretRecordKeyEvent(event);
    switch (result) {
      case ShortcutRecordIgnore():
        // Absorb all non-trigger / KeyUp / repeat events while recording so
        // parent handlers (e.g. Space play/pause or Esc back) never fire.
        return KeyEventResult.handled;
      case ShortcutRecordCancel():
        _stopRecording();
        return KeyEventResult.handled;
      case ShortcutRecordClear():
        final registry = widget.settingsStore.shortcutRegistry;
        final next = registry.withBinding(activeId, null);
        widget.settingsStore.update((s) => s.copyWith(shortcutOverrides: next));
        _stopRecording();
        return KeyEventResult.handled;
      case ShortcutRecordReserved():
        setState(() => _statusErrorKey = 'shortcuts.reservedError');
        return KeyEventResult.handled;
      case ShortcutRecordUnsupported():
        setState(() => _statusErrorKey = 'shortcuts.unsupportedError');
        return KeyEventResult.handled;
      case ShortcutRecordCaptured(:final binding):
        _applyCapturedBinding(activeId, binding);
        return KeyEventResult.handled;
    }
  }

  void _applyCapturedBinding(String actionId, ShortcutBinding binding) {
    final registry = widget.settingsStore.shortcutRegistry;
    final conflict = registry.findConflict(actionId, binding);
    if (conflict != null) {
      _stopRecording();
      unawaited(_showConflictDialog(
        targetActionId: actionId,
        candidate: binding,
        conflict: conflict,
      ));
      return;
    }
    final next = registry.withBinding(actionId, binding);
    widget.settingsStore.update((s) => s.copyWith(shortcutOverrides: next));
    _stopRecording();
  }

  Future<void> _requestResetRow(ShortcutActionDefinition action) async {
    final registry = widget.settingsStore.shortcutRegistry;
    final defaultBinding = action.defaultBinding;
    if (defaultBinding != null) {
      final conflict = registry.findConflict(action.id, defaultBinding);
      if (conflict != null) {
        await _showConflictDialog(
          targetActionId: action.id,
          candidate: defaultBinding,
          conflict: conflict,
          isReset: true,
        );
        return;
      }
    }
    final next = registry.withReset(action.id);
    widget.settingsStore.update((s) => s.copyWith(shortcutOverrides: next));
    setState(() => _statusErrorKey = null);
  }

  Future<void> _showConflictDialog({
    required String targetActionId,
    required ShortcutBinding candidate,
    required ShortcutActionDefinition conflict,
    bool isReset = false,
  }) async {
    if (_isConflictDialogOpen || !mounted) return;
    _isConflictDialogOpen = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          final conflictLabel = dialogContext.t(conflict.descriptionKey);
          return AlertDialog(
            key: const Key('shortcut_conflict_dialog'),
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.r16),
              side: const BorderSide(color: AppColors.border),
            ),
            title: Text(
              dialogContext.t('shortcuts.conflictTitle'),
              style: AppTypography.title.copyWith(color: AppColors.text),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: _buildKeyChips(candidate.displayLabel),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  dialogContext.t(
                    'shortcuts.conflictBody',
                    args: {'action': conflictLabel},
                  ),
                  style: AppTypography.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                key: const Key('shortcut_conflict_cancel'),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(dialogContext.t('common.cancel')),
              ),
              TextButton(
                key: const Key('shortcut_conflict_reassign'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(dialogContext.t('shortcuts.reassign')),
              ),
            ],
          );
        },
      );

      if (confirmed == true && mounted) {
        final registry = widget.settingsStore.shortcutRegistry;
        final next = isReset
            ? registry.withReset(targetActionId, clearActionId: conflict.id)
            : registry.withBinding(
                targetActionId,
                candidate,
                clearActionId: conflict.id,
              );
        widget.settingsStore.update((s) => s.copyWith(shortcutOverrides: next));
        setState(() => _statusErrorKey = null);
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'Shortcuts',
        'Conflict resolution dialog failed',
        e,
        st,
      );
    } finally {
      _isConflictDialogOpen = false;
    }
  }

  Future<void> _resetAll() async {
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('shortcut_reset_all_confirm_dialog'),
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.r16),
          side: const BorderSide(color: AppColors.border),
        ),
        title: Text(
          dialogContext.t('shortcuts.resetAllConfirmTitle'),
          style: AppTypography.title.copyWith(color: AppColors.text),
        ),
        content: Text(
          dialogContext.t('shortcuts.resetAllConfirmBody'),
          style: AppTypography.body.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            key: const Key('shortcut_reset_all_cancel_button'),
            autofocus: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.t('common.cancel')),
          ),
          ElevatedButton(
            key: const Key('shortcut_reset_all_confirm_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.t('shortcuts.resetAll')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    widget.settingsStore.update((s) => s.copyWith(shortcutOverrides: const {}));
    _stopRecording();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settingsStore,
      builder: (context, _) {
        final registry = widget.settingsStore.shortcutRegistry;
        final recordingDef = _recordingActionId == null
            ? null
            : registry.actionById(_recordingActionId!);

        return Focus(
          focusNode: _recordFocusNode,
          onKeyEvent: _handleRecordKeyEvent,
          onFocusChange: (hasFocus) {
            if (!hasFocus && _recordingActionId != null) {
              _stopRecording();
            }
          },
          child: SettingsCard(
            title: context.t('settings.sectionShortcuts'),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  GlassPillButton(
                    key: const Key('settings_open_shortcuts_cheat_sheet'),
                    label: context.t('settings.openShortcutsCheatSheet'),
                    leadingIcon: Icons.keyboard_outlined,
                    size: GlassButtonSize.small,
                    onPressed: () => showShortcutsCheatSheetDialog(
                      context,
                      registry: registry,
                    ),
                  ),
                  GlassPillButton(
                    key: const Key('settings_shortcuts_reset_all'),
                    label: context.t('shortcuts.resetAll'),
                    leadingIcon: Icons.restart_alt,
                    size: GlassButtonSize.small,
                    onPressed: registry.hasAnyOverride ? _resetAll : null,
                  ),
                ],
              ),
              if (recordingDef != null) ...[
                const SizedBox(height: 12),
                Container(
                  key: const Key('shortcuts_recording_banner'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentFill,
                    borderRadius: BorderRadius.circular(AppSpacing.r10),
                    border: Border.all(color: AppColors.accent),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.t(
                          'shortcuts.recordingFor',
                          args: {
                            'action': context.t(recordingDef.descriptionKey),
                          },
                        ),
                        style: AppTypography.bodyStrong.copyWith(
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.t('shortcuts.recordHint'),
                        style: AppTypography.caption.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_statusErrorKey != null) ...[
                const SizedBox(height: 10),
                Container(
                  key: const Key('shortcuts_reserved_warning'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSpacing.r10),
                    border: Border.all(
                      color: AppColors.danger.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.block_outlined,
                        size: 16,
                        color: AppColors.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.t(_statusErrorKey!),
                          style: AppTypography.caption.copyWith(
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              for (final area in ShortcutArea.values) ...[
                _buildAreaGroup(context, registry, area),
              ],
              const Divider(color: AppColors.borderSubtle, height: 24),
              Row(
                key: const Key('shortcuts_media_keys_note'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsetsDirectional.only(top: 2),
                    child: Icon(
                      Icons.info_outline,
                      size: 15,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.t('shortcuts.mediaKeysNote'),
                      style: AppTypography.caption.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAreaGroup(
    BuildContext context,
    ShortcutRegistry registry,
    ShortcutArea area,
  ) {
    final actions = registry.customizableActionsForArea(area);
    if (actions.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 4, bottom: 6),
            child: Text(
              context.t(shortcutAreaLabelKey(area)),
              style: AppTypography.bodyStrong.copyWith(
                color: AppColors.accent,
              ),
            ),
          ),
          for (var i = 0; i < actions.length; i++) ...[
            _buildActionRow(context, registry, actions[i]),
            if (i < actions.length - 1)
              const Divider(color: AppColors.borderSubtle, height: 14),
          ],
        ],
      ),
    );
  }

  Widget _buildActionRow(
    BuildContext context,
    ShortcutRegistry registry,
    ShortcutActionDefinition action,
  ) {
    final isRecording = _recordingActionId == action.id;
    final isCustomized = registry.isCustomized(action.id);
    final label = registry.displayLabelFor(action.id);
    final showScopeBadge = action.scope != AppShortcutScope.global;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.t(action.descriptionKey),
                  style: AppTypography.body.copyWith(color: AppColors.text),
                ),
                if (showScopeBadge) ...[
                  const SizedBox(height: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.fillGlass,
                      borderRadius: BorderRadius.circular(AppSpacing.r10),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Text(
                      context.t(shortcutScopeLabelKey(action.scope)),
                      style: AppTypography.caption.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Tooltip(
            message: context.t('shortcuts.clickToRecordTooltip'),
            child: InkWell(
              key: Key('shortcut_bind_${action.id}'),
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(AppSpacing.r10),
              onTap: () {
                if (isRecording) {
                  _stopRecording();
                } else {
                  _startRecording(action.id);
                }
              },
              child: Container(
                constraints: const BoxConstraints(minWidth: 132, minHeight: 32),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: isRecording
                      ? AppColors.accentFill
                      : AppColors.fillControl,
                  borderRadius: BorderRadius.circular(AppSpacing.r10),
                  border: Border.all(
                    color:
                        isRecording ? AppColors.accent : AppColors.borderSubtle,
                  ),
                ),
                alignment: Alignment.center,
                child: isRecording
                    ? Text(
                        context.t('shortcuts.pressKeys'),
                        style: AppTypography.micro.copyWith(
                          color: AppColors.text,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : (label == null || label.isEmpty)
                        ? Text(
                            context.t('shortcuts.notSet'),
                            style: AppTypography.micro.copyWith(
                              color: AppColors.textMuted,
                            ),
                          )
                        : Directionality(
                            textDirection: TextDirection.ltr,
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: _buildKeyChips(label),
                            ),
                          ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GlassIconButton(
            key: Key('shortcut_reset_${action.id}'),
            icon: Icons.restart_alt,
            size: GlassButtonSize.small,
            tooltip: context.t('shortcuts.resetRow'),
            semanticLabel: context.t('shortcuts.resetRow'),
            onPressed: isCustomized ? () => _requestResetRow(action) : null,
          ),
        ],
      ),
    );
  }

  List<Widget> _buildKeyChips(String keyCombination) {
    final tokens = formatShortcutKeyChips(keyCombination);
    final widgets = <Widget>[];
    for (var i = 0; i < tokens.length; i++) {
      if (i > 0) {
        widgets.add(
          Text(
            '+',
            style: AppTypography.micro.copyWith(color: AppColors.textMuted),
          ),
        );
      }
      widgets.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.fillGlass,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Text(
            tokens[i],
            style: AppTypography.micro.copyWith(
              color: AppColors.accent,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }
    return widgets;
  }
}
