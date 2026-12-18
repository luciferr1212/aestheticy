import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/result.dart';
import '../../diagnostics/app_logger.dart';
import '../../features/collections/user_collections.dart';
import '../../features/smart_playlists/smart_playlist_models.dart';
import '../../library/models.dart';
import '../../library/user_data_access_mode.dart';
import '../common/error_presenter.dart';
import '../glass/glass_button.dart';
import '../l10n/app_strings.dart';
import '../l10n/number_format.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Resolves localized display name for [smartPlaylist] (built-ins use AppStrings).
String localizedSmartPlaylistName(
  BuildContext context,
  SmartPlaylist smartPlaylist,
) {
  final key = SmartPlaylistBuiltIns.titleKeyFor(smartPlaylist.builtinKey);
  if (key != null) {
    return context.t(key);
  }
  return smartPlaylist.name;
}

class _DraftRuleRow {
  SmartField field;
  SmartOp op;
  final TextEditingController textCtrl;
  final TextEditingController minCtrl;
  final TextEditingController maxCtrl;
  int? playlistId;

  _DraftRuleRow({
    required this.field,
    required this.op,
    String text = '',
    String minText = '',
    String maxText = '',
    this.playlistId,
  })  : textCtrl = TextEditingController(text: text),
        minCtrl = TextEditingController(text: minText),
        maxCtrl = TextEditingController(text: maxText);

  factory _DraftRuleRow.fromRule(SmartRule rule) {
    if (rule.field == SmartField.inPlaylist) {
      return _DraftRuleRow(
        field: rule.field,
        op: rule.op,
        playlistId: rule.value is int ? rule.value as int : null,
      );
    }
    if (rule.op == SmartOp.between && rule.value is List) {
      final list = rule.value as List;
      return _DraftRuleRow(
        field: rule.field,
        op: rule.op,
        minText: list.isNotEmpty ? '${list[0]}' : '',
        maxText: list.length > 1 ? '${list[1]}' : '',
      );
    }
    if (rule.field.type == SmartFieldType.date &&
        (rule.op == SmartOp.before || rule.op == SmartOp.after) &&
        rule.value is num) {
      final dt = DateTime.fromMillisecondsSinceEpoch((rule.value as num).round());
      final formatted =
          '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      return _DraftRuleRow(
        field: rule.field,
        op: rule.op,
        text: formatted,
      );
    }
    return _DraftRuleRow(
      field: rule.field,
      op: rule.op,
      text: rule.value == null ? '' : '${rule.value}',
    );
  }

  SmartRule? toSmartRule() {
    if (op.isUnary) {
      return SmartRule(field: field, op: op);
    }
    switch (field.type) {
      case SmartFieldType.text:
        return SmartRule(field: field, op: op, value: textCtrl.text.trim());
      case SmartFieldType.number:
        if (op == SmartOp.between) {
          final a = num.tryParse(minCtrl.text.trim());
          final b = num.tryParse(maxCtrl.text.trim());
          if (a == null || b == null) return null;
          return SmartRule(field: field, op: op, value: [a, b]);
        }
        final v = num.tryParse(textCtrl.text.trim());
        if (v == null) return null;
        return SmartRule(field: field, op: op, value: v);
      case SmartFieldType.date:
        if (op == SmartOp.withinLastDays || op == SmartOp.notPlayedInDays) {
          final days = int.tryParse(textCtrl.text.trim());
          if (days == null || days < 0) return null;
          return SmartRule(field: field, op: op, value: days);
        }
        final raw = textCtrl.text.trim();
        final parsedDt = DateTime.tryParse(raw);
        if (parsedDt != null) {
          return SmartRule(
            field: field,
            op: op,
            value: parsedDt.millisecondsSinceEpoch,
          );
        }
        final epoch = int.tryParse(raw);
        if (epoch == null) return null;
        return SmartRule(field: field, op: op, value: epoch);
      case SmartFieldType.boolean:
        return SmartRule(field: field, op: op);
      case SmartFieldType.playlist:
        final pid = playlistId;
        if (pid == null || pid <= 0) return null;
        return SmartRule(field: field, op: op, value: pid);
    }
  }

  void dispose() {
    textCtrl.dispose();
    minCtrl.dispose();
    maxCtrl.dispose();
  }
}

/// Modal sheet allowing users to create or edit rule-based smart playlists.
class SmartPlaylistEditorSheet extends StatefulWidget {
  /// User collections coordinator for saving & previewing rules.
  final UserCollections collections;

  /// Existing smart playlist when editing, or `null` when creating new.
  final SmartPlaylist? existing;

  /// Optional initial name/rules when duplicating.
  final String? initialName;

  /// Optional preset rules when duplicating.
  final SmartPlaylistRules? initialRules;

  /// Creates a [SmartPlaylistEditorSheet].
  const SmartPlaylistEditorSheet({
    super.key,
    required this.collections,
    this.existing,
    this.initialName,
    this.initialRules,
  });

  /// Opens the smart playlist editor modal sheet and returns whether changes saved.
  static Future<bool?> show(
    BuildContext context, {
    required UserCollections collections,
    SmartPlaylist? existing,
    String? initialName,
    SmartPlaylistRules? initialRules,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.r16)),
      ),
      builder: (_) => SmartPlaylistEditorSheet(
        collections: collections,
        existing: existing,
        initialName: initialName,
        initialRules: initialRules,
      ),
    );
  }

  @override
  State<SmartPlaylistEditorSheet> createState() =>
      _SmartPlaylistEditorSheetState();
}

class _SmartPlaylistEditorSheetState extends State<SmartPlaylistEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _limitCtrl;
  late SmartMatchMode _matchMode;
  late SmartField _sortField;
  late SmartSortDir _sortDir;
  final List<_DraftRuleRow> _rows = [];
  Timer? _previewTimer;
  int _previewCount = 0;
  int _previewRequestToken = 0;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final seedRules = widget.initialRules ??
        widget.existing?.rules ??
        SmartPlaylistRules(
          rules: const [
            SmartRule(
              field: SmartField.artist,
              op: SmartOp.contains,
              value: '',
            ),
          ],
        );
    _nameCtrl = TextEditingController(
      text: widget.initialName ?? widget.existing?.name ?? '',
    );
    _limitCtrl = TextEditingController(
      text: seedRules.limit?.toString() ?? '',
    );
    _matchMode = seedRules.match;
    _sortField =
        seedRules.sort.field.isSortable ? seedRules.sort.field : SmartField.title;
    _sortDir = seedRules.sort.dir;
    for (final rule in seedRules.rules) {
      _rows.add(_DraftRuleRow.fromRule(rule));
    }
    if (_rows.isEmpty) {
      _rows.add(
        _DraftRuleRow(
          field: SmartField.title,
          op: SmartOp.contains,
        ),
      );
    }
    _schedulePreview();
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    _nameCtrl.dispose();
    _limitCtrl.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  SmartPlaylistRules? _buildCurrentRules() {
    final compiled = <SmartRule>[];
    for (final row in _rows) {
      final rule = row.toSmartRule();
      if (rule == null) return null;
      compiled.add(rule);
    }
    final rawLimit = _limitCtrl.text.trim();
    int? parsedLimit;
    if (rawLimit.isNotEmpty) {
      final val = int.tryParse(rawLimit);
      if (val == null || val <= 0) return null;
      parsedLimit = val > kSmartPlaylistMaxResults ? kSmartPlaylistMaxResults : val;
    }
    return SmartPlaylistRules(
      match: _matchMode,
      rules: compiled,
      sort: SmartSortSpec(field: _sortField, dir: _sortDir),
      limit: parsedLimit,
    );
  }

  void _schedulePreview() {
    _previewTimer?.cancel();
    _previewRequestToken++;
    _previewTimer = Timer(const Duration(milliseconds: 120), _runPreview);
  }

  Future<void> _runPreview() async {
    final token = ++_previewRequestToken;
    final rules = _buildCurrentRules();
    if (rules == null) {
      if (mounted && token == _previewRequestToken) {
        setState(() => _previewCount = 0);
      }
      return;
    }
    try {
      final count = await widget.collections.countSmartPlaylistRules(rules);
      if (mounted && token == _previewRequestToken) {
        setState(() => _previewCount = count);
      }
    } catch (e, st) {
      AppLogger.instance.debug(
        'SmartPlaylistEditor',
        'Live rule preview count failed',
        e,
        st,
      );
    }
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final rules = _buildCurrentRules();
    if (name.isEmpty || rules == null || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      if (widget.existing != null) {
        await widget.collections.updateSmartPlaylist(
          id: widget.existing!.id,
          name: name,
          rules: rules,
        );
      } else {
        await widget.collections.createSmartPlaylist(name: name, rules: rules);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on UserDataReadOnlyException catch (e, st) {
      AppLogger.instance.warn(
        'SmartPlaylistEditor',
        'Save smart playlist blocked in safe read-only mode',
        e,
        st,
      );
      if (mounted) {
        setState(() => _isSaving = false);
        if (widget.collections.onReadOnlyBlocked == null) {
          ErrorPresenter.show(
            context,
            DatabaseFailure(
              code: 'userdata_read_only',
              messageKey: e.messageKey,
              cause: e,
              stackTrace: st,
            ),
          );
        }
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'SmartPlaylistEditor',
        'Failed saving smart playlist',
        e,
        st,
      );
      if (mounted) {
        setState(() => _isSaving = false);
        if (widget.collections.onError == null) {
          ErrorPresenter.show(
            context,
            AppError.fromException(e, st, 'error.userDataActionFailed'),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final playlists = widget.collections.playlists;
    final canSave = _nameCtrl.text.trim().isNotEmpty &&
        _buildCurrentRules() != null &&
        !_isSaving &&
        !widget.collections.isReadOnly;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.existing != null
                          ? context.t('smartPlaylists.editorTitleEdit')
                          : context.t('smartPlaylists.editorTitleNew'),
                      style: AppTypography.title.copyWith(color: AppColors.text),
                    ),
                  ),
                  Text(
                    context.t('smartPlaylists.livePreview', args: {
                      'count': context.formatCountLocalized(_previewCount),
                    }),
                    key: const Key('smart_playlist_live_preview'),
                    style: AppTypography.caption.copyWith(
                      color: AppColors.accentSoft,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('smart_playlist_name_field'),
                controller: _nameCtrl,
                onChanged: (_) => setState(() {}),
                style: AppTypography.body,
                decoration: InputDecoration(
                  labelText: context.t('smartPlaylists.nameLabel'),
                  filled: true,
                  fillColor: AppColors.fillControl,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.r10),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    context.t('smartPlaylists.matchLabel'),
                    style: AppTypography.bodyStrong,
                  ),
                  const SizedBox(width: 12),
                  ChoiceChip(
                    key: const Key('smart_playlist_match_all'),
                    label: Text(context.t('smartPlaylists.matchAll')),
                    selected: _matchMode == SmartMatchMode.all,
                    onSelected: (_) {
                      setState(() => _matchMode = SmartMatchMode.all);
                      _schedulePreview();
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    key: const Key('smart_playlist_match_any'),
                    label: Text(context.t('smartPlaylists.matchAny')),
                    selected: _matchMode == SmartMatchMode.any,
                    onSelected: (_) {
                      setState(() => _matchMode = SmartMatchMode.any);
                      _schedulePreview();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) => _buildRuleRow(idx, playlists),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: const Key('smart_playlist_add_rule'),
                  onPressed: () {
                    setState(() {
                      _rows.add(
                        _DraftRuleRow(
                          field: SmartField.title,
                          op: SmartOp.contains,
                        ),
                      );
                    });
                    _schedulePreview();
                  },
                  icon: const Icon(Icons.add),
                  label: Text(context.t('smartPlaylists.addRule')),
                ),
              ),
              const Divider(color: AppColors.borderSubtle, height: 24),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<SmartField>(
                      isExpanded: true,
                      initialValue: _sortField,
                      decoration: InputDecoration(
                        labelText: context.t('smartPlaylists.sortBy'),
                        isDense: true,
                      ),
                      items: [
                        for (final f in SmartField.values)
                          if (f.isSortable)
                            DropdownMenuItem(
                              value: f,
                              child: Text(
                                context.t('smartPlaylists.field.${f.wireName}'),
                              ),
                            ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _sortField = val);
                          _schedulePreview();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<SmartSortDir>(
                      isExpanded: true,
                      initialValue: _sortDir,
                      decoration: const InputDecoration(isDense: true),
                      items: [
                        for (final d in SmartSortDir.values)
                          DropdownMenuItem(
                            value: d,
                            child: Text(
                              context.t('smartPlaylists.dir.${d.wireName}'),
                            ),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _sortDir = val);
                          _schedulePreview();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 140,
                    child: TextField(
                      key: const Key('smart_playlist_limit_field'),
                      controller: _limitCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => _schedulePreview(),
                      decoration: InputDecoration(
                        labelText: context.t('smartPlaylists.limitLabel'),
                        hintText: context.t('smartPlaylists.limitHint'),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    key: const Key('smart_playlist_cancel_button'),
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(context.t('common.cancel')),
                  ),
                  const SizedBox(width: 12),
                  GlassPillButton(
                    key: const Key('smart_playlist_save_button'),
                    label: context.t('smartPlaylists.save'),
                    variant: GlassButtonVariant.primary,
                    size: GlassButtonSize.medium,
                    onPressed: canSave ? _save : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRuleRow(int idx, List<PlaylistSummary> playlists) {
    final row = _rows[idx];
    final allowedOps = SmartOp.allowedFor(row.field);

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<SmartField>(
            key: Key('smart_rule_field_$idx'),
            isExpanded: true,
            initialValue: row.field,
            isDense: true,
            items: [
              for (final f in SmartField.values)
                DropdownMenuItem(
                  value: f,
                  child: Text(context.t('smartPlaylists.field.${f.wireName}')),
                ),
            ],
            onChanged: (val) {
              if (val == null || val == row.field) return;
              setState(() {
                row.field = val;
                final newOps = SmartOp.allowedFor(val);
                if (!newOps.contains(row.op)) {
                  row.op = newOps.first;
                }
                if (val == SmartField.inPlaylist &&
                    row.playlistId == null &&
                    playlists.isNotEmpty) {
                  row.playlistId = playlists.first.id;
                }
              });
              _schedulePreview();
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<SmartOp>(
            key: Key('smart_rule_op_$idx'),
            isExpanded: true,
            initialValue: allowedOps.contains(row.op) ? row.op : allowedOps.first,
            isDense: true,
            items: [
              for (final op in allowedOps)
                DropdownMenuItem(
                  value: op,
                  child: Text(context.t('smartPlaylists.op.${op.wireName}')),
                ),
            ],
            onChanged: (val) {
              if (val == null) return;
              setState(() => row.op = val);
              _schedulePreview();
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 4,
          child: _buildRuleValueControl(idx, row, playlists),
        ),
        if (_rows.length > 1)
          IconButton(
            key: Key('smart_rule_remove_$idx'),
            tooltip: context.t('smartPlaylists.removeRule'),
            icon: const Icon(Icons.close, size: 18),
            onPressed: () {
              setState(() {
                _rows.removeAt(idx).dispose();
              });
              _schedulePreview();
            },
          ),
      ],
    );
  }

  Widget _buildRuleValueControl(
    int idx,
    _DraftRuleRow row,
    List<PlaylistSummary> playlists,
  ) {
    if (row.op.isUnary) {
      return const SizedBox.shrink();
    }
    if (row.field == SmartField.inPlaylist) {
      final validId = playlists.any((p) => p.id == row.playlistId)
          ? row.playlistId
          : (playlists.isNotEmpty ? playlists.first.id : null);
      if (row.playlistId != validId) {
        row.playlistId = validId;
      }
      return DropdownButtonFormField<int>(
        key: Key('smart_rule_playlist_$idx'),
        isExpanded: true,
        initialValue: validId,
        isDense: true,
        hint: Text(context.t('smartPlaylists.selectPlaylist')),
        items: [
          for (final pl in playlists)
            DropdownMenuItem(
              value: pl.id,
              child: BidiText(pl.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (val) {
          setState(() => row.playlistId = val);
          _schedulePreview();
        },
      );
    }
    if (row.op == SmartOp.between) {
      return Row(
        children: [
          Expanded(
            child: TextField(
              key: Key('smart_rule_min_$idx'),
              controller: row.minCtrl,
              keyboardType: TextInputType.number,
              onChanged: (_) => _schedulePreview(),
              decoration: InputDecoration(
                isDense: true,
                hintText: context.t('smartPlaylists.valueLabel'),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(context.t('smartPlaylists.and')),
          ),
          Expanded(
            child: TextField(
              key: Key('smart_rule_max_$idx'),
              controller: row.maxCtrl,
              keyboardType: TextInputType.number,
              onChanged: (_) => _schedulePreview(),
              decoration: InputDecoration(
                isDense: true,
                hintText: context.t('smartPlaylists.valueLabel'),
              ),
            ),
          ),
        ],
      );
    }
    final isDays =
        row.op == SmartOp.withinLastDays || row.op == SmartOp.notPlayedInDays;
    return TextField(
      key: Key('smart_rule_value_$idx'),
      controller: row.textCtrl,
      keyboardType: (row.field.type == SmartFieldType.number || isDays)
          ? TextInputType.number
          : TextInputType.text,
      onChanged: (_) => _schedulePreview(),
      decoration: InputDecoration(
        isDense: true,
        hintText: isDays
            ? context.t('smartPlaylists.daysHint')
            : context.t('smartPlaylists.valueLabel'),
      ),
    );
  }
}
