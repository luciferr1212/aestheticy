import 'dart:async';

import 'package:flutter/material.dart';

import '../../ui/glass/glass_scope.dart';
import '../../ui/l10n/app_strings.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';
import 'v2_button.dart';
import 'v2_surface.dart';

/// Semantic severity for [V2ToastItem] (`PatternToast.dc.html`).
enum V2ToastKind {
  /// Neutral informational toast (auto-dismiss 5 s).
  info,

  /// Success confirmation toast (auto-dismiss 5 s, or 8 s with Undo).
  success,

  /// Caution toast (stays until closed or acted on).
  warning,

  /// Error/failure toast (stays until closed or acted on).
  danger,
}

/// Optional action attached to a [V2ToastItem].
class V2ToastAction {
  /// Already localized button label.
  final String label;

  /// Callback invoked when the user activates the action.
  final VoidCallback onPressed;

  /// Whether this action is the primary (sand) action in a 2-button row.
  final bool isPrimary;

  /// Creates a [V2ToastAction].
  const V2ToastAction({
    required this.label,
    required this.onPressed,
    this.isPrimary = false,
  });
}

/// Immutable descriptor for a queued or visible toast.
class V2ToastItem {
  /// Unique identifier assigned by [ToastController].
  final String id;

  /// Semantic tone.
  final V2ToastKind kind;

  /// Already localized primary message / title.
  final String title;

  /// Optional already localized secondary line below [title].
  final String? description;

  /// Optional single-line Undo action (uses the compact `WITH UNDO` grid).
  final V2ToastAction? undoAction;

  /// Optional actions row below [description] (capped at 2 buttons).
  final List<V2ToastAction> actions;

  /// Resolved auto-dismiss duration (`null` = stays until dismissed).
  final Duration? autoDismissDuration;

  /// Timestamp when the toast entered the visible stack.
  final DateTime createdAt;

  /// Creates a [V2ToastItem].
  const V2ToastItem({
    required this.id,
    required this.kind,
    required this.title,
    this.description,
    this.undoAction,
    this.actions = const [],
    required this.autoDismissDuration,
    required this.createdAt,
  });

  /// Whether this item renders the single-line Undo variant.
  bool get isUndoLayout =>
      undoAction != null &&
      (description == null || description!.isEmpty) &&
      actions.isEmpty;
}

/// Cancellable timer handle used by [ToastController] so tests can inject
/// deterministic fake timers without waiting in real time.
abstract class V2ToastTimer {
  /// Cancels the pending timer callback.
  void cancel();
}

/// Factory returning a [V2ToastTimer] that invokes [onTick] after [duration].
typedef V2ToastTimerFactory = V2ToastTimer Function(
  Duration duration,
  VoidCallback onTick,
);

class _DartToastTimer implements V2ToastTimer {
  final Timer _timer;

  _DartToastTimer(Duration duration, VoidCallback onTick)
      : _timer = Timer(duration, onTick);

  @override
  void cancel() => _timer.cancel();
}

V2ToastTimer _defaultTimerFactory(Duration duration, VoidCallback onTick) =>
    _DartToastTimer(duration, onTick);

/// Default Undo toast duration from `systemUi.toast.autoDismissMs.undo`.
const Duration kV2ToastUndoDuration =
    Duration(milliseconds: V2SystemUi.toastAutoDismissUndoMs);

/// Controller managing the UI v2 toast queue, stacking order, auto-dismiss
/// timers, and hover-pause behaviour.
///
/// Timers and current time are injectable via [timerFactory] and [now] so
/// tests never wait or depend on wall-clock time.
class ToastController extends ChangeNotifier {
  /// Maximum number of simultaneously visible stacked toasts.
  final int maxVisible;

  final V2ToastTimerFactory _timerFactory;
  final DateTime Function() _now;

  final List<V2ToastItem> _visible = [];
  final List<V2ToastItem> _queue = [];
  final Map<String, V2ToastTimer> _timers = {};
  final Map<String, DateTime> _timerStartedAt = {};
  final Map<String, Duration> _remaining = {};
  final Set<String> _pausedIds = {};

  int _nextId = 1;
  bool _disposed = false;

  /// Creates a [ToastController].
  ToastController({
    this.maxVisible = 3,
    V2ToastTimerFactory? timerFactory,
    DateTime Function()? now,
  })  : assert(maxVisible >= 1),
        _timerFactory = timerFactory ?? _defaultTimerFactory,
        _now = now ?? DateTime.now;

  /// Currently visible toasts in display order (oldest on top, newest at bottom).
  List<V2ToastItem> get visibleToasts => List.unmodifiable(_visible);

  /// Toasts waiting behind [visibleToasts] in FIFO order.
  List<V2ToastItem> get queuedToasts => List.unmodifiable(_queue);

  /// Default auto-dismiss duration for [kind] using `systemUi.toast` tokens
  /// and `stage6-08-patterns-spec.md` §3 rules.
  static Duration? defaultDurationFor(
    V2ToastKind kind, {
    bool hasUndo = false,
  }) {
    if (hasUndo && (kind == V2ToastKind.info || kind == V2ToastKind.success)) {
      return kV2ToastUndoDuration;
    }
    return switch (kind) {
      V2ToastKind.info =>
        const Duration(milliseconds: V2SystemUi.toastAutoDismissInfoMs),
      V2ToastKind.success =>
        const Duration(milliseconds: V2SystemUi.toastAutoDismissSuccessMs),
      V2ToastKind.warning => V2SystemUi.toastAutoDismissWarningMs == null
          ? null
          : Duration(milliseconds: V2SystemUi.toastAutoDismissWarningMs!),
      V2ToastKind.danger => V2SystemUi.toastAutoDismissErrorMs == null
          ? null
          : Duration(milliseconds: V2SystemUi.toastAutoDismissErrorMs!),
    };
  }

  /// Enqueues and displays a toast, returning its unique ID.
  ///
  /// Pass [duration] to explicitly override the default auto-dismiss duration.
  /// Set [persist] to `true` to keep the toast visible until closed/acted on.
  String show({
    required V2ToastKind kind,
    required String title,
    String? description,
    V2ToastAction? undoAction,
    List<V2ToastAction> actions = const [],
    Duration? duration,
    bool persist = false,
  }) {
    final id = 'v2_toast_${_nextId++}';
    final effectiveDuration = persist
        ? null
        : (duration ?? defaultDurationFor(kind, hasUndo: undoAction != null));
    final cappedActions =
        actions.length > 2 ? actions.sublist(0, 2) : List.of(actions);

    final item = V2ToastItem(
      id: id,
      kind: kind,
      title: title,
      description: description,
      undoAction: undoAction,
      actions: cappedActions,
      autoDismissDuration: effectiveDuration,
      createdAt: _now(),
    );

    if (_visible.length < maxVisible) {
      _activate(item);
    } else {
      _queue.add(item);
    }
    _notify();
    return id;
  }

  /// Dismisses the toast matching [id] from either the visible stack or queue.
  void dismiss(String id) {
    _cancelTimer(id);
    _remaining.remove(id);
    _pausedIds.remove(id);

    final visibleIndex = _visible.indexWhere((t) => t.id == id);
    if (visibleIndex != -1) {
      _visible.removeAt(visibleIndex);
      if (_queue.isNotEmpty && _visible.length < maxVisible) {
        _activate(_queue.removeAt(0));
      }
      _notify();
      return;
    }

    final queuedIndex = _queue.indexWhere((t) => t.id == id);
    if (queuedIndex != -1) {
      _queue.removeAt(queuedIndex);
      _notify();
    }
  }

  /// Dismisses all visible and queued toasts immediately.
  void dismissAll() {
    if (_visible.isEmpty && _queue.isEmpty) return;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _timerStartedAt.clear();
    _remaining.clear();
    _pausedIds.clear();
    _visible.clear();
    _queue.clear();
    _notify();
  }

  /// Pauses auto-dismiss for [id] (e.g. while hovered).
  void pause(String id) {
    if (_pausedIds.contains(id)) return;
    final timer = _timers.remove(id);
    final startedAt = _timerStartedAt.remove(id);
    final remaining = _remaining[id];
    if (timer == null || startedAt == null || remaining == null) return;
    timer.cancel();
    final elapsed = _now().difference(startedAt);
    final left = remaining - elapsed;
    _remaining[id] = left.isNegative ? Duration.zero : left;
    _pausedIds.add(id);
  }

  /// Resumes auto-dismiss for [id] using its remaining duration.
  void resume(String id) {
    if (!_pausedIds.remove(id)) return;
    final remaining = _remaining[id];
    if (remaining == null) return;
    final exists = _visible.any((t) => t.id == id);
    if (!exists) {
      _remaining.remove(id);
      return;
    }
    if (remaining == Duration.zero) {
      dismiss(id);
      return;
    }
    _scheduleTimer(id, remaining);
  }

  void _activate(V2ToastItem item) {
    _visible.add(item);
    final duration = item.autoDismissDuration;
    if (duration != null) {
      _remaining[item.id] = duration;
      _scheduleTimer(item.id, duration);
    }
  }

  void _scheduleTimer(String id, Duration duration) {
    _cancelTimer(id);
    _timerStartedAt[id] = _now();
    _timers[id] = _timerFactory(duration, () => dismiss(id));
  }

  void _cancelTimer(String id) {
    _timers.remove(id)?.cancel();
    _timerStartedAt.remove(id);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _timerStartedAt.clear();
    _remaining.clear();
    _pausedIds.clear();
    super.dispose();
  }
}

/// Positioned overlay rendering stacked [V2ToastCard] widgets bottom-centre
/// at `bottom: 112` (`V2SystemUi.toastBottom`), above the player bar.
class ToastOverlay extends StatelessWidget {
  /// Controller supplying visible toasts and dismissal callbacks.
  final ToastController controller;

  /// Bottom offset in logical pixels (defaults to `V2SystemUi.toastBottom`).
  final double bottomOffset;

  /// Creates a [ToastOverlay].
  const ToastOverlay({
    super.key,
    required this.controller,
    this.bottomOffset = V2SystemUi.toastBottom,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final toasts = controller.visibleToasts;
        if (toasts.isEmpty) {
          return const SizedBox.shrink();
        }
        return PositionedDirectional(
          start: 0.0,
          end: 0.0,
          bottom: bottomOffset,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < toasts.length; i++) ...[
                  if (i > 0) const SizedBox(height: V2Space.s2),
                  _V2AnimatedToastEntry(
                    key: ValueKey(toasts[i].id),
                    item: toasts[i],
                    onDismiss: () => controller.dismiss(toasts[i].id),
                    onHoverEnter: () => controller.pause(toasts[i].id),
                    onHoverExit: () => controller.resume(toasts[i].id),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _V2AnimatedToastEntry extends StatefulWidget {
  final V2ToastItem item;
  final VoidCallback onDismiss;
  final VoidCallback onHoverEnter;
  final VoidCallback onHoverExit;

  const _V2AnimatedToastEntry({
    super.key,
    required this.item,
    required this.onDismiss,
    required this.onHoverEnter,
    required this.onHoverExit,
  });

  @override
  State<_V2AnimatedToastEntry> createState() => _V2AnimatedToastEntryState();
}

class _V2AnimatedToastEntryState extends State<_V2AnimatedToastEntry>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: V2Motion.structural,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final motion = V2Motion.resolve(
      reduceMotion: _reduceMotion,
      normalDuration: V2Motion.structural,
      normalCurve: V2Motion.decelerate,
    );
    _anim.duration = motion.duration;
    if (_anim.status == AnimationStatus.dismissed) {
      _anim.forward();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = _reduceMotion ? Curves.linear : V2Motion.decelerate;
    final curved = CurvedAnimation(parent: _anim, curve: curve);

    final Widget card = V2ToastCard(
      item: widget.item,
      onDismiss: widget.onDismiss,
      onHoverEnter: widget.onHoverEnter,
      onHoverExit: widget.onHoverExit,
    );

    if (_reduceMotion) {
      return FadeTransition(opacity: curved, child: card);
    }
    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) {
        final t = curved.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0.0, (1.0 - t) * 12.0),
            child: child,
          ),
        );
      },
      child: card,
    );
  }
}

/// Visual card for a single glass toast (`PatternToast.dc.html`).
class V2ToastCard extends StatelessWidget {
  /// Toast data to display.
  final V2ToastItem item;

  /// Callback invoked when the close button or action closes the toast.
  final VoidCallback onDismiss;

  /// Optional hover-enter callback (pauses auto-dismiss).
  final VoidCallback? onHoverEnter;

  /// Optional hover-exit callback (resumes auto-dismiss).
  final VoidCallback? onHoverExit;

  /// Creates a [V2ToastCard].
  const V2ToastCard({
    super.key,
    required this.item,
    required this.onDismiss,
    this.onHoverEnter,
    this.onHoverExit,
  });

  (IconData, Color) _resolveTone(V2ThemeTokens tokens) {
    return switch (item.kind) {
      V2ToastKind.info => (Icons.info_outline_rounded, tokens.textPrimary),
      V2ToastKind.success => (Icons.check_rounded, tokens.success),
      V2ToastKind.warning => (Icons.warning_amber_rounded, tokens.warning),
      V2ToastKind.danger => (Icons.warning_amber_rounded, tokens.danger),
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final (iconData, toneColor) = _resolveTone(tokens);
    final closeLabel = context.t('common.close');

    final Widget closeButton = V2Button.icon(
      icon: Icons.close_rounded,
      semanticLabel: closeLabel,
      variant: V2ButtonVariant.ghost,
      size: V2ButtonSize.sm,
      onPressed: onDismiss,
    );

    final Widget content;
    if (item.isUndoLayout) {
      final undo = item.undoAction!;
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(iconData, size: 20.0, color: toneColor),
          const SizedBox(width: V2Space.s3),
          Expanded(
            child: Text(
              item.title,
              style: tokens.typography.body.copyWith(
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: V2Space.s2),
          _V2ToastUndoAction(
            label: undo.label,
            onPressed: () {
              undo.onPressed();
              onDismiss();
            },
          ),
          const SizedBox(width: V2Space.s1),
          closeButton,
        ],
      );
    } else {
      final hasDescription =
          item.description != null && item.description!.isNotEmpty;
      final hasActions = item.actions.isNotEmpty;
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 1.0),
            child: Icon(iconData, size: 20.0, color: toneColor),
          ),
          const SizedBox(width: V2Space.s3),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: tokens.typography.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
                if (hasDescription) ...[
                  const SizedBox(height: 2.0),
                  Text(
                    item.description!,
                    style: tokens.typography.bodyS.copyWith(
                      color: tokens.textSecondary,
                      height: 18.0 / 12.0,
                    ),
                  ),
                ],
                if (hasActions) ...[
                  const SizedBox(height: 10.0),
                  Wrap(
                    spacing: V2Space.s2,
                    runSpacing: V2Space.s2,
                    children: [
                      for (final action in item.actions)
                        V2Button(
                          label: action.label,
                          variant: action.isPrimary
                              ? V2ButtonVariant.primary
                              : V2ButtonVariant.ghost,
                          size: V2ButtonSize.md,
                          onPressed: () {
                            action.onPressed();
                            onDismiss();
                          },
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: V2Space.s2),
          closeButton,
        ],
      );
    }

    return Semantics(
      liveRegion: true,
      child: MouseRegion(
        onEnter: onHoverEnter != null ? (_) => onHoverEnter!() : null,
        onExit: onHoverExit != null ? (_) => onHoverExit!() : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: V2SystemUi.toastWidth,
          ),
          child: SizedBox(
            width: V2SystemUi.toastWidth,
            child: V2Surface(
              kind: V2SurfaceKind.glass,
              elevation: V2SurfaceElevation.e4,
              borderRadius: V2SystemUi.toastRadius,
              glassTier: V2GlassTier.floating,
              padding: const EdgeInsetsDirectional.fromSTEB(16.0, 14.0, 12.0, 14.0),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

class _V2ToastUndoAction extends StatefulWidget {
  final String label;
  final VoidCallback onPressed;

  const _V2ToastUndoAction({
    required this.label,
    required this.onPressed,
  });

  @override
  State<_V2ToastUndoAction> createState() => _V2ToastUndoActionState();
}

class _V2ToastUndoActionState extends State<_V2ToastUndoAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          child: Container(
            height: V2Layout.controlHeightSm,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 10.0),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _hovered ? tokens.stateHover : Colors.transparent,
              borderRadius: BorderRadius.circular(V2Radius.control),
            ),
            child: Text(
              widget.label,
              style: tokens.typography.body.copyWith(
                fontWeight: FontWeight.w700,
                color: tokens.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
