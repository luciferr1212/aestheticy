import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show KeyDownEvent, KeyRepeatEvent;

import '../../audio/audio_models.dart';
import '../../audio/playback_controller.dart';
import '../../features/collections/user_collections.dart';
import '../glass/glass_button.dart';
import '../l10n/app_strings.dart';
import '../l10n/number_format.dart';
import '../settings/app_shortcuts.dart';
import '../settings/settings_store.dart';
import '../shell/app_navigator.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'widgets/queue_row.dart';

/// Shared interactive playback queue list reused by the full [QueueView] page
/// and the compact docked [SidePanel].
class QueueContent extends StatefulWidget {
  /// The audio playback controller coordinating queue and engine.
  final PlaybackController controller;

  /// Application navigator for album/artist/playlist destinations.
  final AppNavigator navigator;

  /// Persistent user settings store.
  final SettingsStore settingsStore;

  /// User collections for favorites and playlist management.
  final UserCollections? userCollections;

  /// Whether to use compact styling suitable for the docked side panel (280–320 px).
  final bool compact;

  /// Whether the internal keyboard-navigation [Focus] node should autofocus.
  final bool autofocus;

  /// Optional padding applied to the scrollable list.
  final EdgeInsets? padding;

  /// Creates a [QueueContent].
  const QueueContent({
    super.key,
    required this.controller,
    required this.navigator,
    required this.settingsStore,
    this.userCollections,
    this.compact = false,
    this.autofocus = true,
    this.padding,
  });

  @override
  State<QueueContent> createState() => _QueueContentState();
}

class _QueueContentState extends State<QueueContent>
    with SingleTickerProviderStateMixin {
  /// Session-only expanded/collapsed state keyed by the active controller so
  /// SidePanel and QueueView share it within a session without persisting it.
  static final Expando<bool> _sessionEarlierExpanded =
      Expando<bool>('queueEarlierExpanded');

  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  late final AnimationController _earlierAnimController;

  StreamSubscription<void>? _queueSub;
  StreamSubscription<AudioSource?>? _currentSub;

  int? _selectedEntryId;
  int? _selectionAnchorEntryId;
  final Set<int> _selectedEntryIds = <int>{};

  bool get _showEarlier => _sessionEarlierExpanded[widget.controller] ?? false;

  set _showEarlier(bool value) {
    _sessionEarlierExpanded[widget.controller] = value;
  }

  int get _resolvedSelectedIndex {
    final id = _selectedEntryId;
    if (id == null) return -1;
    return widget.controller.queue.indexOfEntryId(id);
  }

  int _visibleStartIndex(List<QueueEntry> entries, int currentIndex) {
    if (entries.isEmpty || currentIndex <= 0 || _showEarlier) return 0;
    return currentIndex < entries.length ? currentIndex : 0;
  }

  void _pruneHiddenSelection() {
    final entries = widget.controller.queue.entries;
    final currentIndex = widget.controller.queue.currentIndex;
    final minIdx = _visibleStartIndex(entries, currentIndex);
    final visibleIds = <int>{
      for (var i = minIdx; i < entries.length; i++) entries[i].id,
    };

    _selectedEntryIds.removeWhere((id) => !visibleIds.contains(id));
    if (_selectedEntryId != null && !visibleIds.contains(_selectedEntryId)) {
      _selectedEntryId =
          _selectedEntryIds.isNotEmpty ? _selectedEntryIds.first : null;
    }
    if (_selectedEntryIds.isEmpty) {
      final fallbackCur = widget.controller.queue.currentEntry?.id;
      if (fallbackCur != null && visibleIds.contains(fallbackCur)) {
        _selectedEntryId = fallbackCur;
        _selectedEntryIds.add(fallbackCur);
      } else if (minIdx < entries.length) {
        _selectedEntryId = entries[minIdx].id;
        _selectedEntryIds.add(entries[minIdx].id);
      }
    }
    if (_selectionAnchorEntryId != null &&
        !visibleIds.contains(_selectionAnchorEntryId)) {
      _selectionAnchorEntryId = _selectedEntryId;
    }
  }

  @override
  void initState() {
    super.initState();
    _earlierAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      value: _showEarlier ? 1.0 : 0.0,
    );

    final initialId = widget.controller.queue.currentEntry?.id;
    _selectedEntryId = initialId;
    _selectionAnchorEntryId = initialId;
    if (initialId != null) {
      _selectedEntryIds.add(initialId);
    }

    _queueSub = widget.controller.queueChangeStream.listen((_) {
      if (!mounted) return;
      setState(_pruneHiddenSelection);
    });

    _currentSub = widget.controller.currentStream.listen((_) {
      if (!mounted) return;
      setState(_pruneHiddenSelection);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final cur = widget.controller.queue.currentIndex;
      if (_showEarlier && cur > 0) {
        _scrollToQueueIndex(cur, smooth: false);
      }
    });
  }

  @override
  void dispose() {
    _queueSub?.cancel();
    _currentSub?.cancel();
    _earlierAnimController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _toggleEarlier() {
    final next = !_showEarlier;
    final reduceMotion = widget.settingsStore.settings.reduceMotion;
    setState(() {
      _showEarlier = next;
      if (!next) {
        _pruneHiddenSelection();
      }
    });
    if (next) {
      if (reduceMotion) {
        _earlierAnimController.value = 1.0;
      } else {
        unawaited(_earlierAnimController.forward(from: 0.0));
      }
    } else {
      _earlierAnimController.value = 0.0;
    }
  }

  void _scrollToQueueIndex(int queueIndex, {required bool smooth}) {
    if (!_scrollController.hasClients || queueIndex < 0) return;
    final entries = widget.controller.queue.entries;
    final minIdx = _visibleStartIndex(
      entries,
      widget.controller.queue.currentIndex,
    );
    final visibleIndex = (queueIndex - minIdx).clamp(0, entries.length);
    const itemExtent = 56.0;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final targetOffset = (visibleIndex * itemExtent - 120.0).clamp(
      0.0,
      maxScroll,
    );
    if (smooth && !widget.settingsStore.settings.reduceMotion) {
      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    } else {
      _scrollController.jumpTo(targetOffset);
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final primaryFocus = FocusManager.instance.primaryFocus;
    final focusCtx = primaryFocus?.context;
    final isTextFieldFocused = focusCtx != null &&
        (focusCtx.widget is EditableText ||
            focusCtx.findAncestorWidgetOfExactType<EditableText>() != null);

    if (isTextFieldFocused) return KeyEventResult.ignored;

    final entries = widget.controller.queue.entries;
    final curIdx = widget.controller.queue.currentIndex;
    final minVisibleIdx = _visibleStartIndex(entries, curIdx);
    final isAlt = isAltModifierPressed();
    final isCtrl = isCtrlModifierPressed();
    final isShift = isShiftModifierPressed();

    // Ctrl+A selects all currently visible rows (never hidden earlier rows)
    if (isCtrl && !isAlt && isSelectAllKey(event)) {
      if (minVisibleIdx >= entries.length) return KeyEventResult.ignored;
      setState(() {
        _selectedEntryIds
          ..clear()
          ..addAll([
            for (var i = minVisibleIdx; i < entries.length; i++) entries[i].id,
          ]);
        _selectionAnchorEntryId = entries[minVisibleIdx].id;
        _selectedEntryId = entries.last.id;
      });
      return KeyEventResult.handled;
    }

    if (isDeleteKey(event)) {
      final visibleIds = <int>{
        for (var i = minVisibleIdx; i < entries.length; i++) entries[i].id,
      };
      final rawTargets = _selectedEntryIds.isNotEmpty
          ? _selectedEntryIds.toSet()
          : (_selectedEntryId != null ? <int>{_selectedEntryId!} : <int>{});
      final targetIds = rawTargets.where(visibleIds.contains).toSet();
      if (targetIds.isNotEmpty) {
        var earliestRemovedIdx = -1;
        for (var i = minVisibleIdx; i < entries.length; i++) {
          if (targetIds.contains(entries[i].id)) {
            earliestRemovedIdx = i;
            break;
          }
        }
        if (earliestRemovedIdx >= minVisibleIdx) {
          int? nextSelectedId;
          for (var i = earliestRemovedIdx; i < entries.length; i++) {
            if (!targetIds.contains(entries[i].id)) {
              nextSelectedId = entries[i].id;
              break;
            }
          }
          if (nextSelectedId == null) {
            for (var i = earliestRemovedIdx - 1; i >= minVisibleIdx; i--) {
              if (!targetIds.contains(entries[i].id)) {
                nextSelectedId = entries[i].id;
                break;
              }
            }
          }

          setState(() {
            _selectedEntryId = nextSelectedId;
            _selectionAnchorEntryId = nextSelectedId;
            _selectedEntryIds
              ..clear()
              ..addAll(nextSelectedId != null ? [nextSelectedId] : const []);
          });
          widget.controller.removeEntriesFromQueue(targetIds);
          return KeyEventResult.handled;
        }
      }
    }

    // Move selected upcoming row shortcuts (customizable)
    final selectedIdx = _resolvedSelectedIndex;
    final registry = widget.settingsStore.shortcutRegistry;

    if (registry.matches(event, 'queue.moveUp')) {
      if (selectedIdx > curIdx + 1 && selectedIdx < entries.length) {
        final to = selectedIdx - 1;
        widget.controller.moveInQueue(selectedIdx, to);
        return KeyEventResult.handled;
      }
    } else if (registry.matches(event, 'queue.moveDown')) {
      if (selectedIdx > curIdx && selectedIdx < entries.length - 1) {
        final to = selectedIdx + 1;
        widget.controller.moveInQueue(selectedIdx, to);
        return KeyEventResult.handled;
      }
    } else if (!isAlt && isArrowDownKey(event)) {
      if (minVisibleIdx >= entries.length) return KeyEventResult.ignored;
      final nextIdx = selectedIdx < minVisibleIdx
          ? minVisibleIdx
          : (selectedIdx < entries.length - 1 ? selectedIdx + 1 : selectedIdx);
      if (selectedIdx < entries.length - 1) {
        final nextEntry = entries[nextIdx];
        setState(() {
          _selectedEntryId = nextEntry.id;
          if (isShift && _selectionAnchorEntryId != null) {
            final anchorIdx =
                widget.controller.queue.indexOfEntryId(_selectionAnchorEntryId!);
            if (anchorIdx >= minVisibleIdx) {
              final lo = anchorIdx < nextIdx ? anchorIdx : nextIdx;
              final hi = anchorIdx > nextIdx ? anchorIdx : nextIdx;
              _selectedEntryIds
                ..clear()
                ..addAll([for (var i = lo; i <= hi; i++) entries[i].id]);
            } else {
              _selectionAnchorEntryId = nextEntry.id;
              _selectedEntryIds
                ..clear()
                ..add(nextEntry.id);
            }
          } else {
            _selectionAnchorEntryId = nextEntry.id;
            _selectedEntryIds
              ..clear()
              ..add(nextEntry.id);
          }
        });
        _scrollToQueueIndex(nextIdx, smooth: true);
        return KeyEventResult.handled;
      }
    } else if (!isAlt && isArrowUpKey(event)) {
      if (minVisibleIdx >= entries.length) return KeyEventResult.ignored;
      if (selectedIdx == minVisibleIdx) {
        // Already at the first visible row; never step into hidden earlier rows.
        return KeyEventResult.handled;
      }
      final prevIdx = selectedIdx < minVisibleIdx
          ? entries.length - 1
          : (selectedIdx > minVisibleIdx ? selectedIdx - 1 : minVisibleIdx);
      final prevEntry = entries[prevIdx];
      setState(() {
        _selectedEntryId = prevEntry.id;
        if (isShift && _selectionAnchorEntryId != null) {
          final anchorIdx =
              widget.controller.queue.indexOfEntryId(_selectionAnchorEntryId!);
          if (anchorIdx >= minVisibleIdx) {
            final lo = anchorIdx < prevIdx ? anchorIdx : prevIdx;
            final hi = anchorIdx > prevIdx ? anchorIdx : prevIdx;
            _selectedEntryIds
              ..clear()
              ..addAll([for (var i = lo; i <= hi; i++) entries[i].id]);
          } else {
            _selectionAnchorEntryId = prevEntry.id;
            _selectedEntryIds
              ..clear()
              ..add(prevEntry.id);
          }
        } else {
          _selectionAnchorEntryId = prevEntry.id;
          _selectedEntryIds
            ..clear()
            ..add(prevEntry.id);
        }
      });
      _scrollToQueueIndex(prevIdx, smooth: true);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _handleRowSelection(
    QueueEntry entry,
    int index,
    List<QueueEntry> entries,
  ) {
    final isCtrl = isCtrlModifierPressed();
    final isShift = isShiftModifierPressed();
    final minVisibleIdx = _visibleStartIndex(
      entries,
      widget.controller.queue.currentIndex,
    );
    if (index < minVisibleIdx) return;

    setState(() {
      if (isShift && _selectionAnchorEntryId != null) {
        final anchorIdx =
            widget.controller.queue.indexOfEntryId(_selectionAnchorEntryId!);
        if (anchorIdx >= minVisibleIdx) {
          final lo = anchorIdx < index ? anchorIdx : index;
          final hi = anchorIdx > index ? anchorIdx : index;
          _selectedEntryIds
            ..clear()
            ..addAll([for (var i = lo; i <= hi; i++) entries[i].id]);
          _selectedEntryId = entry.id;
          return;
        }
      }
      if (isCtrl) {
        if (!_selectedEntryIds.remove(entry.id)) {
          _selectedEntryIds.add(entry.id);
        }
        _selectedEntryId = entry.id;
        _selectionAnchorEntryId = entry.id;
        return;
      }
      _selectedEntryId = entry.id;
      _selectionAnchorEntryId = entry.id;
      _selectedEntryIds
        ..clear()
        ..add(entry.id);
    });
  }

  Widget _buildProxyDecorator(
    Widget child,
    int index,
    Animation<double> animation,
  ) {
    final reduceMotion = widget.settingsStore.settings.reduceMotion;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final animValue = reduceMotion
            ? 1.0
            : CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              ).value;
        final scale = reduceMotion ? 1.0 : (1.0 + 0.025 * animValue);
        final opacity = reduceMotion ? 1.0 : (0.85 + 0.15 * animValue);
        return Transform.scale(
          scale: scale,
          child: Opacity(
            opacity: opacity,
            child: Material(
              color: Colors.transparent,
              elevation: 0,
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildEarlierHeader(BuildContext context, int earlierCount) {
    final reduceMotion = widget.settingsStore.settings.reduceMotion;
    final label = context.t(
      'queue.earlierInQueue',
      args: {'count': context.formatCountLocalized(earlierCount)},
    );

    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 4),
      child: Semantics(
        button: true,
        toggled: _showEarlier,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const Key('queue_earlier_toggle'),
            onTap: _toggleEarlier,
            borderRadius: BorderRadius.circular(AppSpacing.r10),
            hoverColor: AppColors.fillControl,
            child: Container(
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: widget.compact ? 8 : 10,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: AppColors.fillGlass,
                borderRadius: BorderRadius.circular(AppSpacing.r10),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Row(
                children: [
                  AnimatedRotation(
                    turns: _showEarlier ? 0.5 : 0.0,
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    child: const Icon(
                      Icons.expand_more,
                      size: 16,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.controller.queue.entries;
    final currentIndex = widget.controller.queue.currentIndex;
    final currentEntry = widget.controller.queue.currentEntry;
    final earlierCount = currentIndex > 0 ? currentIndex : 0;
    final upcomingCount = currentIndex >= 0
        ? (entries.length - currentIndex - 1).clamp(0, entries.length)
        : entries.length;
    final hasUpcoming = upcomingCount > 0;
    final visibleStart = _visibleStartIndex(entries, currentIndex);
    final visibleCount = entries.length - visibleStart;
    final reduceMotion = widget.settingsStore.settings.reduceMotion;

    // Identify upcoming groups for section headers
    var hasUpcomingUserQueued = false;
    var hasUpcomingContext = false;
    int? firstUpcomingUserQueuedIndex;
    int? firstUpcomingContextIndex;

    if (currentIndex >= 0) {
      for (var i = currentIndex + 1; i < entries.length; i++) {
        if (entries[i].isUserQueued) {
          hasUpcomingUserQueued = true;
          firstUpcomingUserQueuedIndex ??= i;
        } else {
          hasUpcomingContext = true;
          firstUpcomingContextIndex ??= i;
        }
      }
    }

    final showUpcomingHeaders = hasUpcomingUserQueued && hasUpcomingContext;

    Widget? compactCountWidget;
    if (widget.compact && entries.isNotEmpty) {
      final countLabel = hasUpcoming
          ? context.t(
              'queue.upcomingCount',
              args: {'count': context.formatCountLocalized(upcomingCount)},
            )
          : context.t('queue.noUpcoming');
      Widget text = Text(
        countLabel,
        key: const Key('side_panel_queue_count'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.caption.copyWith(
          color: AppColors.textSecondary,
        ),
      );
      if (_showEarlier && earlierCount > 0) {
        text = Tooltip(
          key: const Key('side_panel_queue_total_tooltip'),
          message: context.t(
            'queue.totalInQueue',
            args: {'count': context.formatCountLocalized(entries.length)},
          ),
          child: text,
        );
      }
      compactCountWidget = text;
    }

    return Focus(
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      onKeyEvent: _handleKeyEvent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (compactCountWidget != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: 12,
                end: 12,
                bottom: 6,
              ),
              child: Row(
                children: [
                  Expanded(child: compactCountWidget),
                  if (hasUpcoming) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      fit: FlexFit.loose,
                      child: GlassPillButton(
                        key: const Key('side_panel_queue_clear_upcoming'),
                        label: context.t('queue.clearUpcoming'),
                        size: GlassButtonSize.small,
                        onPressed: () => widget.controller.clearUpcoming(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          Expanded(
            child: entries.isEmpty
                ? _buildEmptyState(context)
                : ReorderableListView.builder(
                    scrollController: _scrollController,
                    padding: widget.padding ??
                        (widget.compact
                            ? const EdgeInsets.symmetric(horizontal: 6)
                            : null),
                    header: earlierCount > 0
                        ? _buildEarlierHeader(context, earlierCount)
                        : null,
                    buildDefaultDragHandles: false,
                    proxyDecorator: _buildProxyDecorator,
                    onReorderItem: (oldVisibleIndex, newVisibleIndex) {
                      widget.controller.moveInQueue(
                        visibleStart + oldVisibleIndex,
                        visibleStart + newVisibleIndex,
                      );
                    },
                    itemCount: visibleCount,
                    itemBuilder: (context, visibleIndex) {
                      final queueIndex = visibleStart + visibleIndex;
                      final entry = entries[queueIndex];
                      final isEarlierRow =
                          currentIndex >= 0 && queueIndex < currentIndex;
                      final showUserHeader = showUpcomingHeaders &&
                          queueIndex == firstUpcomingUserQueuedIndex;
                      final showContextHeader = showUpcomingHeaders &&
                          queueIndex == firstUpcomingContextIndex;

                      String? headerLabel;
                      Key? headerKey;
                      if (showUserHeader) {
                        headerLabel = context.t('queue.nextInQueue');
                        headerKey = const Key('queue_section_next_in_queue');
                      } else if (showContextHeader) {
                        final album = currentEntry?.source.extras?['album'];
                        if (album != null && album.trim().isNotEmpty) {
                          headerLabel = context.t(
                            'queue.nextFromContext',
                            args: {'context': album.trim()},
                          );
                        } else {
                          headerLabel = context.t('queue.upNext');
                        }
                        headerKey =
                            const Key('queue_section_next_from_context');
                      }

                      final rowWidget = QueueRow(
                        key: ValueKey('queue_row_${entry.id}'),
                        index: queueIndex,
                        dragIndex: visibleIndex,
                        entry: entry,
                        currentIndex: currentIndex,
                        currentEntry: currentEntry,
                        isSelected: _selectedEntryIds.contains(entry.id),
                        compact: widget.compact,
                        controller: widget.controller,
                        navigator: widget.navigator,
                        userCollections: widget.userCollections,
                        totalCount: entries.length,
                        onSelect: ({bool playIfPlain = false}) {
                          final isModified = isCtrlModifierPressed() ||
                              isShiftModifierPressed();
                          _handleRowSelection(entry, queueIndex, entries);
                          _focusNode.requestFocus();
                          if (playIfPlain && !isModified) {
                            widget.controller.playTrack(queueIndex);
                          }
                        },
                      );

                      if (isEarlierRow && !reduceMotion) {
                        return AnimatedBuilder(
                          key: ValueKey('queue_earlier_anim_${entry.id}'),
                          animation: _earlierAnimController,
                          child: rowWidget,
                          builder: (context, child) {
                            final t = Curves.easeOutCubic
                                .transform(_earlierAnimController.value);
                            return Opacity(
                              opacity: t,
                              child: Transform.translate(
                                offset: Offset(0, -6.0 * (1.0 - t)),
                                child: child,
                              ),
                            );
                          },
                        );
                      }

                      if (headerLabel != null) {
                        return Container(
                          key: ValueKey('queue_row_container_${entry.id}'),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 8,
                                  top: 14,
                                  bottom: 6,
                                  end: 8,
                                ),
                                child: Text(
                                  headerLabel,
                                  key: headerKey,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              rowWidget,
                            ],
                          ),
                        );
                      }

                      return rowWidget;
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: widget.compact ? 20 : 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.queue_music,
              size: widget.compact ? 40 : 48,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              context.t('queue.emptyTitle'),
              textAlign: TextAlign.center,
              style: AppTypography.title.copyWith(color: AppColors.text),
            ),
            const SizedBox(height: 4),
            Text(
              context.t('queue.emptyHint'),
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
